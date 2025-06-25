// Local: lib/chat/data/provider/passenger_chat_orchestrator.dart (NOME SUGERIDO)
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:syt/feature/chat/data/provider/chat_manager.dart';
import 'package:syt/historyTrips/data/service/HistoryService.dart';
import 'package:syt/notifications/Ui/notifications.dart' show NotificationService;
import 'package:syt/notifications/data/models/message_payload.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/universalServices/TokenService.dart';

/// Orquestra os listeners de chat em segundo plano para o PASSAGEIRO,
/// espelhando a arquitetura do motorista.
class PassengerChatOrchestrator with ChangeNotifier {
  // Apenas uma assinatura para o stream mestre
  StreamSubscription? _masterSubscription;
  bool _isInitialized = false;

  // Cache para guardar dados das viagens (como o nome do motorista)
  final Map<int, Map<String, dynamic>> _tripDataCache = {};

  // Dependências
  PassengerUnreadMessagesProvider? _unreadMessagesProvider;
  String? _currentUserEmail;
  Box<AppNotification>? _notificationsBox;

  /// Inicializa o serviço, deve ser chamado apenas uma vez.
  Future<void> initialize({
    required PassengerUnreadMessagesProvider unreadProvider,
    required Box<AppNotification> notificationsBox,
  }) async {
    if (_isInitialized) return;

    _unreadMessagesProvider = unreadProvider;
    _notificationsBox = notificationsBox;
    _isInitialized = true;

    debugPrint("[PassengerChatOrchestrator] Inicializando...");
    await _setupAllListeners();
  }

  /// Configura o listener mestre para todas as mensagens de chat.
  Future<void> _setupAllListeners() async {
    _currentUserEmail ??= await TokenService.getLoggedInUserEmail();
    if (_currentUserEmail == null) {
      debugPrint("[PassengerChatOrchestrator] Email do usuário não encontrado. Abortando.");
      return;
    }

    // 1. Pega o histórico de viagens para popular o cache
    final history = await HistoryService.getTravelHistory() ?? [];
    for (var tripData in history) {
      final data = tripData as Map<String, dynamic>;
      final travelId = data['travel_id'] as int?;
      if (travelId != null) {
        _tripDataCache[travelId] = data;
      }
    }
    debugPrint("[PassengerChatOrchestrator] Cache de dados de viagem populado com ${_tripDataCache.length} registros.");

    // (Opcional) Você pode manter a lógica de sincronização de histórico via REST aqui se desejar
    // for (var trip in _tripDataCache.values) {
    //   await _syncChatHistoryForTravel(trip);
    // }

    // 2. Cancela qualquer listener antigo para evitar duplicatas
    await _masterSubscription?.cancel();

    // 3. Cria UM ÚNICO LISTENER para o stream mestre de mensagens
    _masterSubscription = PassengerChatManager.allMessagesStream.listen(_handleMessage);
    debugPrint("[PassengerChatOrchestrator] Listener mestre configurado. Ouvindo todas as mensagens do passageiro.");

    // 4. Manda o Manager abrir todas as conexões de WebSocket necessárias
    await PassengerChatManager.openAllActive();
  }

  /// Função única que trata TODAS as mensagens recebidas pelo WebSocket.
  void _handleMessage(ChatMessagePayload payload) {
    final int travelId = payload.travelId;

    if (_unreadMessagesProvider == null || _currentUserEmail == null) {
      debugPrint("[PassengerChatOrchestrator] Dependências não prontas. Ignorando mensagem.");
      return;
    }

    // Verifica se a mensagem é do próprio usuário (passageiro)
    final bool isSelfMessage = payload.senderId?.toLowerCase() == _currentUserEmail!.toLowerCase();
    if (isSelfMessage) {
      return; // Ignora mensagens do próprio usuário
    }

    // Verifica se o chat para esta viagem já está aberto na tela
    if (_unreadMessagesProvider!.openedChatSheetId == travelId) {
      return; // Não mostra notificação se o usuário já está vendo a conversa
    }
    
    debugPrint("[PassengerChatOrchestrator] Mensagem recebida para viagem #$travelId. Processando notificação.");

    // Incrementa o contador de mensagens não lidas
    _unreadMessagesProvider!.incrementUnreadCount(travelId);

    // Busca o nome do motorista no cache
    final String chatName = (_tripDataCache[travelId]?['driver_name'] as String?) ?? 'Viagem #$travelId';

    // Cria e salva a notificação no Hive (para a tela de notificações)
    final newNotification = AppNotification(
      id: "${payload.timestamp?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch}_ws_passenger_$travelId",
      title: "$chatName (Viagem #$travelId)",
      body: payload.text,
      timestamp: payload.timestamp ?? DateTime.now(),
      type: 'chat_websocket_passenger',
      payload: {'travel_id': travelId, 'driver_name': chatName},
      isRead: false,
    );
    _notificationsBox?.put(newNotification.id, newNotification);

    // Dispara a notificação PUSH
    NotificationService.showNotification(
      id: travelId,
      title: newNotification.title,
      body: newNotification.body,
      payload: '{"type": "chat_passenger", "travel_id": $travelId}',
      channelId: 'passenger_chat_messages',
      channelName: 'Mensagens de Viagem (Passageiro)',
      threadIdentifier: "chat_passenger_$travelId",
    );
  }

  @override
  void dispose() {
    debugPrint("[PassengerChatOrchestrator] dispose() chamado.");
    _masterSubscription?.cancel();
    _isInitialized = false;
    super.dispose();
  }
}