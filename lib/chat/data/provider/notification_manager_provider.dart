// Local: lib/chat/data/provider/passenger_chat_notification_manager.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/chat/data/models/ChatModel.dart';
import 'package:syt/chat/data/provider/chat_manager.dart';
import 'package:syt/chat/data/service/HistoryChatService.dart';
import 'package:syt/historyTrips/data/service/HistoryService.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';

// Se você usar ChangeNotifier para este provider:
// import 'package:flutter/material.dart'; // Para ChangeNotifier

class PassengerChatNotificationManager with ChangeNotifier {
  // Adicionado ChangeNotifier para espelhar
  List<StreamSubscription> _chatSubscriptions = [];
  bool _isInitialized = false;

  // Dependências injetadas/configuradas
  PassengerUnreadMessagesProvider? _unreadMessagesProvider;
  String? _currentUserEmail;
  // Dependências que serão injetadas
  Box<AppNotification>? _notificationsBox;
  Box<String>? _timestampsBox;
  String? _effectiveLoggedInUserId;
  // Método de inicialização, similar ao do motorista
  Future<void> initialize({
    required PassengerUnreadMessagesProvider unreadProvider,
    required Box<AppNotification> notificationsBox, // Adicionada dependência
    required Box<String> timestampsBox, // Adicionada dependência
    String? loggedInUserId, // Adicionada dependência
  }) async {
    _unreadMessagesProvider = unreadProvider;
    _notificationsBox = notificationsBox; // Armazenar
    _timestampsBox = timestampsBox; // Armazenar
    _effectiveLoggedInUserId = loggedInUserId;

    if (!_isInitialized) {
      debugPrint(
          "[PassengerChatNotificationManager] Initializing listeners...");

      // Obter email do usuário atual do SharedPreferences se não foi passado
      if (_currentUserEmail == null || _currentUserEmail!.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        _currentUserEmail = prefs.getString('user_email')?.toLowerCase().trim();
      }

      if (_currentUserEmail == null || _currentUserEmail!.isEmpty) {
        debugPrint(
            "[PassengerChatNotificationManager] ERRO: Email do usuário atual não pôde ser obtido. Setup abortado.");
        return;
      }
      debugPrint(
          "[PassengerChatNotificationManager] Email do usuário atual: $_currentUserEmail");

      await _setupAllChatListeners(); // Método principal que contém a lógica
      _isInitialized = true;
      // notifyListeners(); // Se houver algo para notificar na UI após a inicialização
    } else {
      debugPrint("[PassengerChatNotificationManager] Already initialized.");
    }
    return;
  }

  Future<void> _setupAllChatListeners() async {
  debugPrint(
      "[PassengerChatNotificationManager._setupAllChatListeners] ETAPA 1: Iniciando...");

  if (_unreadMessagesProvider == null) {
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] ERRO: PassengerUnreadMessagesProvider não inicializado.");
    return;
  }
  if (_currentUserEmail == null || _currentUserEmail!.isEmpty) {
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] ERRO: Email do usuário atual não definido.");
    return;
  }

  // 1. Reabrir conexões ativas de chat
  await PassengerChatManager.openAllActive();
  debugPrint(
      "[PassengerChatNotificationManager._setupAllChatListeners] ETAPA 2: PassengerChatManager.openAllActive() concluído.");

  // 2. Obter histórico de viagens
  final history = await HistoryService.getTravelHistory();

  if (history == null) {
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] Histórico é nulo. Saindo.");
    return;
  }

  if (history.isEmpty) {
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] Histórico vazio. Nada a fazer.");
    return;
  }

  // Ordenar histórico, se necessário
  try {
    history.sort((a, b) {
      DateTime? dateA, dateB;
      final mapA = a as Map<String, dynamic>?;
      final mapB = b as Map<String, dynamic>?;
      dateA = DateTime.tryParse(mapA?['start_date'] as String? ?? '');
      dateB = DateTime.tryParse(mapB?['start_date'] as String? ?? '');
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;
      return dateB.compareTo(dateA);
    });
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] Histórico de viagens ordenado.");
  } catch (e, s) {
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] Erro ao ordenar histórico: $e. Stack: $s. Prosseguindo sem ordenação.");
  }

  final DateTime now = DateTime.now();

  for (var tripData in history) {
    final int? travelId = tripData['travel_id'] as int?;
    final String chatName = tripData['driver_name'] as String? ??
        'Chat da Viagem #${travelId ?? "Desconhecido"}';
    final String? startDateString = tripData['start_date'] as String?;

    if (travelId == null || startDateString == null) {
      debugPrint(
          "[PassengerChatNotificationManager._setupAllChatListeners] Dados incompletos para viagem ID: ${travelId ?? 'N/A'}. Pulando.");
      continue;
    }

    final DateTime? tripStartTime = DateTime.tryParse(startDateString);
    if (tripStartTime == null) {
      debugPrint(
          "[PassengerChatNotificationManager._setupAllChatListeners] Data inválida para viagem #$travelId. Pulando.");
      continue;
    }

    final DateTime chatShouldExpireTime =
        tripStartTime.add(const Duration(hours: 24));
    if (now.isAfter(chatShouldExpireTime)) {
      debugPrint(
          "[PassengerChatNotificationManager._setupAllChatListeners] Chat para viagem #$travelId expirou em ${chatShouldExpireTime.toIso8601String()}. Pulando.");
      continue;
    }

    // ===== ETAPA A: SINCRONIZAÇÃO DE HISTÓRICO DO CHAT =====
    try {
      debugPrint(
          "[PassengerChatNotificationManager._setupAllChatListeners] Sincronizando histórico para #$travelId...");
      
      List<ChatMessage> messagesFromServer =
          await ChatHistoryService.fetchHistory(travelId);

      // Carrega o timestamp da última mensagem processada para essa viagem
      String? lastTimestampStr = _timestampsBox?.get(travelId.toString());
      DateTime lastProcessedTimestamp = lastTimestampStr != null
          ? DateTime.parse(lastTimestampStr)
          : DateTime.fromMillisecondsSinceEpoch(0);

      DateTime newestMessageTimestamp = lastProcessedTimestamp;

      // Filtra mensagens mais recentes que o último timestamp processado
      List<ChatMessage> newMessages = messagesFromServer
          .where((msg) => msg.timestamp.isAfter(lastProcessedTimestamp))
          .toList();

      newMessages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      for (var msg in newMessages) {
        // Se a mensagem não é do passageiro atual (pelo senderId)
        if (msg.senderId?.toLowerCase() != _currentUserEmail) {
          // Cria notificação no Hive
          final newNotification = AppNotification(
            id: "${msg.timestamp.millisecondsSinceEpoch}_hist_$travelId",
            title: "$chatName (Viagem #$travelId)",
            body: msg.text,
            timestamp: msg.timestamp,
            type: 'chat_history_sync',
            payload: {
              'travel_id': travelId,
              'sender_raw_id': msg.senderId ?? '',
              'driver_name': chatName,
            },
            isRead: false,
          );
          await _notificationsBox?.put(newNotification.id, newNotification);
          _unreadMessagesProvider?.incrementUnreadCount(travelId);
          debugPrint(
              "[PassengerChatNotificationManager] Notificação de histórico salva no Hive para viagem #$travelId com ID ${newNotification.id}");
        }

        if (msg.timestamp.isAfter(newestMessageTimestamp)) {
          newestMessageTimestamp = msg.timestamp;
        }
      }

      if (newestMessageTimestamp.isAfter(lastProcessedTimestamp)) {
        await _timestampsBox?.put(
            travelId.toString(), newestMessageTimestamp.toIso8601String());
        debugPrint(
            "[PassengerChatNotificationManager] Timestamp atualizado para viagem #$travelId: $newestMessageTimestamp");
      }
    } catch (e, s) {
      debugPrint(
          "[PassengerChatNotificationManager._setupAllChatListeners] Erro na sincronização de histórico para #$travelId: $e\nStack: $s");
    }

    // ===== ETAPA B: CONFIGURAR LISTENER WEBSOCKET =====
    debugPrint(
        "[PassengerChatNotificationManager._setupAllChatListeners] Configurando listener WebSocket para viagem #$travelId.");
    try {
      var subscription = PassengerChatManager.streamFor(travelId).listen(
        (chatMessageString) {
          _handlePassengerChatMessage(chatMessageString, travelId, chatName);
        },
        onError: (error) {
          debugPrint(
              "[PassengerChatNotificationManager._setupAllChatListeners] Erro no stream para #$travelId: $error");
        },
        onDone: () {
          debugPrint(
              "[PassengerChatNotificationManager._setupAllChatListeners] Stream para #$travelId concluído.");
        },
      );
      _chatSubscriptions.add(subscription);
    } catch (e) {
      debugPrint(
          "[PassengerChatNotificationManager._setupAllChatListeners] Exceção ao configurar listener WebSocket para #$travelId: $e");
    }
  }
  debugPrint(
      "[PassengerChatNotificationManager._setupAllChatListeners] Setup de listeners concluído.");
}


  void _handlePassengerChatMessage(
    String chatMessageString,
    int travelId,
    String chatName, // Nome do motorista
  ) {
    debugPrint(
        "[PassengerChatNotificationManager._handlePassengerChatMessage] Mensagem recebida para #$travelId: $chatMessageString");

    if (_unreadMessagesProvider == null ||
        _currentUserEmail == null ||
        _currentUserEmail!.isEmpty) {
      debugPrint(
          "[PassengerChatNotificationManager._handlePassengerChatMessage] Dependências não prontas ou email do usuário ausente. Ignorando mensagem para #$travelId.");
      return;
    }

    Map<String, dynamic>? messageData;
    String rawMessageContent = chatMessageString; // Para o caso de não ser JSON

    if (chatMessageString.trim().startsWith('{')) {
      try {
        messageData = jsonDecode(chatMessageString);
      } catch (e) {
        debugPrint(
            "[PassengerChatNotificationManager._handlePassengerChatMessage] Falha ao decodificar JSON para #$travelId: $e. Conteúdo: $chatMessageString");
        // messageData permanecerá null, rawMessageContent já tem o valor.
      }
    }

    String senderEmail = '';
    String messageTextToDisplay =
        rawMessageContent; // Fallback para a string original

    if (messageData != null) {
      // No código original do passageiro, o email do remetente vinha de 'user'
      senderEmail = (messageData['user'] ?? '').toString().toLowerCase().trim();
      // E a mensagem de 'message'
      messageTextToDisplay = messageData['message'] ?? rawMessageContent;
    }

    // Se for mensagem do próprio usuário (passageiro), ignora notificações e contagem de não lidas.
    if (_currentUserEmail!.isNotEmpty && senderEmail == _currentUserEmail) {
      debugPrint(
          "[PassengerChatNotificationManager._handlePassengerChatMessage] Mensagem do próprio usuário ($senderEmail) para #$travelId ignorada.");
      return; // Não processa mais esta mensagem para notificações/contagem.
    }

    // Incrementa contagem de mensagens não lidas (APENAS para mensagens de OUTROS - motorista)
    _unreadMessagesProvider!.incrementUnreadCount(travelId);
    // debugPrint("[PassengerChatNotificationManager._handlePassengerChatMessage] -> Chamou incrementUnreadCount para #$travelId. Nova contagem: ${_unreadMessagesProvider!.getUnreadCountForTravel(travelId)}"); // Se tiver esse método

    // Lógica para decidir se mostra a notificação PUSH
    bool showPushNotification = true;
    final int? currentFocusedTripId =
        _unreadMessagesProvider!.focusedTripPageId;
    final int? currentOpenedChatId = _unreadMessagesProvider!.openedChatSheetId;

    if (currentOpenedChatId == travelId) {
      showPushNotification = false;
      debugPrint(
          "[PassengerChatNotificationManager._handlePassengerChatMessage] Chat aberto para #$travelId. Notificação PUSH suprimida.");
    } else if (currentFocusedTripId != null) {
      // Se uma tela de detalhes de viagem está aberta
      if (currentFocusedTripId != travelId) {
        // E é de OUTRA viagem
        showPushNotification = false;
        debugPrint(
            "[PassengerChatNotificationManager._handlePassengerChatMessage] Tela de outra viagem (#$currentFocusedTripId) em foco. Notificação PUSH suprimida para #$travelId.");
      } else {
        // Tela da viagem CORRETA está aberta, mas o chat específico pode estar fechado.
        debugPrint(
            "[PassengerChatNotificationManager._handlePassengerChatMessage] Tela da viagem #$travelId aberta, chat fechado. Notificação PUSH permitida.");
      }
    } else {
      // Nenhuma tela de viagem/chat em foco.
      debugPrint(
          "[PassengerChatNotificationManager._handlePassengerChatMessage] Nenhuma tela de viagem/chat em foco. Notificação PUSH permitida para #$travelId.");
    }

    if (showPushNotification) {
      String notificationTitle =
          "$chatName (Viagem #$travelId)"; // chatName aqui é driver_name
      String notificationBody = messageTextToDisplay;

      NotificationService.showNotification(
        id: travelId, // Usar travelId como ID da notificação.
        title: notificationTitle,
        body: notificationBody,
        payload:
            '{"type": "chat_passenger", "travel_id": $travelId}', // Payload específico do passageiro
        channelId: 'passenger_chat_messages', // Channel ID específico
        channelName: 'Mensagens de Viagem (Passageiro)',
        channelDescription:
            'Notificações de mensagens de motoristas durante viagens.',
        threadIdentifier:
            "chat_passenger_$travelId", // Para agrupar notificações no iOS
      );
      debugPrint(
          "[PassengerChatNotificationManager._handlePassengerChatMessage] Notificação PUSH disparada para #$travelId.");
    }
  }

  Future<void> _syncChatHistoryForTravel(
      int travelId, String chatName, DateTime tripStartTime) async {
    if (_notificationsBox == null ||
        _timestampsBox == null ||
        _unreadMessagesProvider == null) return;

    final DateTime now = DateTime.now();
    // Usar 24h para expiração no passageiro (igual seu código)
    final DateTime expiration = tripStartTime.add(const Duration(hours: 24));
    if (now.isAfter(expiration)) {
      debugPrint(
          "[PassengerChatNotificationManager] Chat para viagem #$travelId expirou, não sincronizando histórico.");
      return;
    }

    try {
      debugPrint(
          "[PassengerChatNotificationManager] Sincronizando histórico para viagem #$travelId...");

      // Buscar histórico do servidor - você precisará criar essa função ou usar uma existente
      // Retorna uma lista de objetos que contenham texto, remetente e timestamp
      List<ChatMessage>? messagesFromServer =
          await ChatHistoryService.fetchHistory(travelId);

      if (messagesFromServer == null || messagesFromServer.isEmpty) {
        debugPrint(
            "[PassengerChatNotificationManager] Nenhuma mensagem no histórico do servidor para #$travelId.");
        return;
      }

      // Pega a última timestamp salva
      String? lastProcessedStr = _timestampsBox!.get(travelId.toString());
      DateTime lastProcessed = lastProcessedStr != null
          ? DateTime.parse(lastProcessedStr)
          : DateTime.fromMillisecondsSinceEpoch(0);

      DateTime latestTimestamp = lastProcessed;

      for (var msg in messagesFromServer) {
        if (msg.timestamp.isAfter(lastProcessed)) {
          bool isSelfMessage = (_effectiveLoggedInUserId != null &&
              _effectiveLoggedInUserId!.isNotEmpty &&
              msg.senderId != null &&
              msg.senderId!.toLowerCase() ==
                  _effectiveLoggedInUserId!.toLowerCase());

          if (!isSelfMessage) {
            final newNotification = AppNotification(
              id: "${msg.timestamp.millisecondsSinceEpoch}_hist_$travelId",
              title: "$chatName (Viagem #$travelId)",
              body: msg.text,
              timestamp: msg.timestamp,
              type: "chat_history_sync",
              payload: {
                "travel_id": travelId,
                "sender_raw_id": msg.senderId,
                "passenger_name": chatName,
              },
              isRead: false,
            );

            await _notificationsBox!.put(newNotification.id, newNotification);
            _unreadMessagesProvider!.incrementUnreadCount(travelId);
            debugPrint(
                "[PassengerChatNotificationManager] Nova notificação adicionada no Hive para #$travelId.");
          }
          if (msg.timestamp.isAfter(latestTimestamp)) {
            latestTimestamp = msg.timestamp;
          }
        }
      }

      if (latestTimestamp.isAfter(lastProcessed)) {
        await _timestampsBox!
            .put(travelId.toString(), latestTimestamp.toIso8601String());
        debugPrint(
            "[PassengerChatNotificationManager] Timestamp atualizado para #$travelId após sincronização: $latestTimestamp");
      }
    } catch (e) {
      debugPrint(
          "[PassengerChatNotificationManager] ERRO ao sincronizar histórico para #$travelId: $e");
    }
  }

  @override
  void dispose() {
    debugPrint("[PassengerChatNotificationManager] dispose() chamado.");
    for (var sub in _chatSubscriptions) {
      sub.cancel();
    }
    _chatSubscriptions.clear();
    _isInitialized = false;
    // _currentUserEmail = null; // Opcional resetar
    // _unreadMessagesProvider = null; // Opcional resetar
    super.dispose(); // Se estiver usando ChangeNotifier
    debugPrint("[PassengerChatNotificationManager] Listeners disposed.");
  }
}
