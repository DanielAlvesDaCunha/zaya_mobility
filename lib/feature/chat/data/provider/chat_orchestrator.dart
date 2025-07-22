// lib/chat/data/provider/passenger_chat_orchestrator.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:syt/feature/chat/data/provider/chat_manager.dart';
import 'package:syt/historyTrips/data/service/history_service.dart';
import 'package:syt/notifications/Ui/notifications.dart' show NotificationService;
import 'package:syt/notifications/data/models/message_payload.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/universalServices/token_service.dart';

/// Orquestra os listeners de chat em segundo plano para o PASSAGEIRO.
///
/// Padrão **singleton**: só existe UMA instância no app.
/// Use ChangeNotifierProvider.value para expor [_instance] na árvore.
class PassengerChatOrchestrator with ChangeNotifier {
  /* ───────────────────────── SINGLETON ───────────────────────── */
  PassengerChatOrchestrator._internal();
  static final PassengerChatOrchestrator _instance =
      PassengerChatOrchestrator._internal();
  factory PassengerChatOrchestrator() => _instance;

  /* ──────────────────────── Propriedades ─────────────────────── */
  StreamSubscription? _masterSubscription;
  bool _isInitialized = false;

  // Cache com dados das viagens (ex.: nome do motorista)
  final Map<int, Map<String, dynamic>> _tripDataCache = {};

  // Dependências injetadas
  PassengerUnreadMessagesProvider? _unreadMessagesProvider;
  String? _currentUserEmail;
  Box<AppNotification>? _notificationsBox;

  /* ────────────────────────── INIT ───────────────────────────── */
  /// Chame uma única vez depois de criar o Provider.
  Future<void> initialize({
    required PassengerUnreadMessagesProvider unreadProvider,
    required Box<AppNotification> notificationsBox,
  }) async {
    if (_isInitialized) return; // já feito

    _unreadMessagesProvider = unreadProvider;
    _notificationsBox = notificationsBox;
    _isInitialized = true;

    debugPrint('[PassengerChatOrchestrator] Inicializando...');
    await _setupAllListeners();
  }

  /* ─────────────────── Configura listeners ───────────────────── */
  Future<void> _setupAllListeners() async {
    _currentUserEmail ??= await TokenService.getLoggedInUserEmail();
    if (_currentUserEmail == null) {
      debugPrint('[PassengerChatOrchestrator] Email não encontrado.');
      return;
    }

    /* 1. Preenche cache de viagens */
    final history = await HistoryService.getTravelHistory() ?? [];
    for (final trip in history) {
      final travelId = trip['travel_id'] as int?;
      if (travelId != null) _tripDataCache[travelId] = Map<String, dynamic>.from(trip);
    }
    debugPrint('[PassengerChatOrchestrator] Cache com ${_tripDataCache.length} viagens.');

    /* 2. Cancela listener anterior (se existir) */
    await _masterSubscription?.cancel();

    /* 3. Cria UM único listener no stream mestre */
    _masterSubscription =
        PassengerChatManager.allMessagesStream.listen(_handleMessage);
    debugPrint('[PassengerChatOrchestrator] Listener mestre configurado.');

    /* 4. Abre/conserva WebSockets relevantes */
    await PassengerChatManager.openAllActive();
  }

  /* ────────────── Tratamento de cada mensagem ──────────────── */
  void _handleMessage(ChatMessagePayload payload) {
    final travelId = payload.travelId;

    if (_unreadMessagesProvider == null || _currentUserEmail == null) return;

    // Ignora mensagens enviadas pelo próprio passageiro
    if (payload.senderId?.toLowerCase() == _currentUserEmail!.toLowerCase()) {
      return;
    }

    // Se o chat dessa viagem já está aberto na tela, não notifica
    if (_unreadMessagesProvider!.openedChatSheetId == travelId) return;

    debugPrint('[PassengerChatOrchestrator] Nova mensagem (#$travelId).');

    /* 1. Incrementa contador */
    _unreadMessagesProvider!.incrementUnreadCount(travelId);

    /* 2. Prepara e persiste notificação */
    final chatName =
        (_tripDataCache[travelId]?['driver_name'] as String?) ?? 'Viagem #$travelId';

    final newNotification = AppNotification(
      id:
          '${payload.timestamp?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch}_ws_passenger_$travelId',
      title: '$chatName (Viagem #$travelId)',
      body: payload.text,
      timestamp: payload.timestamp ?? DateTime.now(),
      type: 'chat_websocket_passenger',
      payload: {'travel_id': travelId, 'driver_name': chatName},
      isRead: false,
    );
    _notificationsBox?.put(newNotification.id, newNotification);

    /* 3. Notificação push */
    NotificationService.showNotification(
      id: travelId,
      title: newNotification.title,
      body: newNotification.body,
      payload: '{"type":"chat_passenger","travel_id":$travelId}',
      channelId: 'passenger_chat_messages',
      channelName: 'Mensagens de Viagem (Passageiro)',
      threadIdentifier: 'chat_passenger_$travelId',
    );
  }

  /* ───────────────────────── Clean-up ───────────────────────── */
  @override
  void dispose() {
    debugPrint('[PassengerChatOrchestrator] dispose() chamado.');
    _masterSubscription?.cancel();
    _isInitialized = false; // caso precise reinicializar manualmente
    super.dispose();
  }
}
