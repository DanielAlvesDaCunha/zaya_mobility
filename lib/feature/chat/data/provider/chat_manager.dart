import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';  // Usando Flutter Secure Storage
import 'package:syt/feature/chat/data/service/history_chat_service.dart';
import 'package:syt/historyTrips/data/service/HistoryService.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:syt/universalServices/TokenService.dart';

class PassengerChatManager {
  static final StreamController<int> _onReconnectedController =
      StreamController<int>.broadcast();

  static Stream<int> get onReconnected => _onReconnectedController.stream;

  static const _host = 'empresas.syt.pt';
  static final Map<int, _ChatEntry> _entries = {};
  static final Set<int> _openingInProgress = {};

  static bool isChatOpen(int travelId) => _entries.containsKey(travelId);

  static Future<void> openAllActive() async {
    debugPrint('[PassengerChatManager] Abrindo conexões ativas...');
    final history = await HistoryService.getTravelHistory() ?? [];
    for (var t in history) {
      final id = t['travel_id'] as int;
      final startDateString = t['start_date'] as String?;
      if (startDateString == null) continue;

      final tripStartTime = DateTime.tryParse(startDateString);
      if (tripStartTime == null) continue;

      final chatExpire = tripStartTime.add(const Duration(hours: 48));
      if (DateTime.now().isBefore(chatExpire)) {
        await _open(id, tripStartTime);
      }
    }
    debugPrint('[PassengerChatManager] Conexões ativas abertas.');
  }

  static Future<void> sendMessage(int travelId, String text) async {
    final entry = _entries[travelId];
    if (entry == null) throw StateError('Chat não aberto para $travelId');
    await entry.send(text);
  }

  static Future<void> ensureChatConnectionForTrip(
      int travelId, DateTime tripStartTime) async {
    final chatExpire = tripStartTime.add(const Duration(hours: 48));
    if (DateTime.now().isBefore(chatExpire)) {
      await _open(travelId, tripStartTime);
    }
  }

  static Future<void> _open(int travelId, DateTime tripStartTime) async {
    if (_entries.containsKey(travelId) || _openingInProgress.contains(travelId))
      return;
    _openingInProgress.add(travelId);

    final connectionExpiryTime = tripStartTime.add(const Duration(hours: 48));
    final timerDuration = connectionExpiryTime.difference(DateTime.now());
    if (timerDuration.isNegative) {
      _openingInProgress.remove(travelId);
      return;
    }

    final jwt = await TokenService.getToken();
    if (jwt == null) {
      _openingInProgress.remove(travelId);
      return;
    }

    final uri = Uri(
      scheme: 'wss',
      host: _host,
      path: '/ws/chat/$travelId/',
      queryParameters: {'token': jwt},
    );

    try {
      final channel = IOWebSocketChannel.connect(
        uri.toString(),
        headers: {
          'Authorization': 'Bearer $jwt',
          'Origin': 'https://$_host',
        },
        pingInterval: const Duration(seconds: 30),
      );

      final controller = StreamController<String>.broadcast();
      late StreamSubscription channelSub;

      final timer = Timer(timerDuration, () => close(travelId));

      void scheduleReconnect() {
        debugPrint(
            '[PassengerChatManager _open] Agendando reconexão para #$travelId em 5 segundos...');
        Future.delayed(const Duration(seconds: 5), () async {
          debugPrint(
              '[PassengerChatManager _open] Tentando reconectar para #$travelId...');
          await _open(travelId, tripStartTime);
        });
      }

      channelSub = channel.stream.cast<String>().listen(
        (raw) {
          if (!controller.isClosed &&
              raw.trim().startsWith('{') &&
              raw.trim().endsWith('}')) {
            controller.add(raw);
          }
        },
        onError: (e) {
          debugPrint(
              '[PassengerChatManager _open] Erro no WebSocket para #$travelId: $e');
          close(travelId);
          scheduleReconnect();
        },
        onDone: () {
          debugPrint(
              '[PassengerChatManager _open] Conexão WebSocket fechada para #$travelId');
          close(travelId);
          scheduleReconnect();
        },
      );

      _entries[travelId] = _ChatEntry(
        channel: channel,
        subscription: channelSub,
        controller: controller,
        timer: timer,
      );
        _onReconnectedController.add(travelId);

      debugPrint(
          '[PassengerChatManager _open] Conexão aberta para #$travelId. Auto-fechamento programado para $connectionExpiryTime.');
    } catch (e) {
      debugPrint(
          '[PassengerChatManager _open] Erro ao conectar WebSocket para #$travelId: $e');
      // Caso dê erro ao tentar conectar, tenta reconectar depois de 5s também
      Future.delayed(
          const Duration(seconds: 5), () => _open(travelId, tripStartTime));
    } finally {
      _openingInProgress.remove(travelId);
    }
  }




  static Stream<String> streamFor(int travelId) {
    final entry = _entries[travelId];
    if (entry == null) throw StateError('Chat não aberto para $travelId');
    return entry.messages;
  }

  static void close(int travelId) {
    final entry = _entries.remove(travelId);
    if (entry == null) return;
    entry._internalClose();
  }

  static Future<void> closeAll() async {
    final ids = _entries.keys.toList();
    for (var id in ids) {
      close(id);
    }
  }
}

class _ChatEntry {
  final WebSocketChannel channel;
  final StreamSubscription subscription;
  final StreamController<String> controller;
  final Timer timer;

  _ChatEntry({
    required this.channel,
    required this.subscription,
    required this.controller,
    required this.timer,
  });

  Stream<String> get messages => controller.stream;

  Future<void> send(String txt) async {
    if (channel.sink != null && channel.closeCode == null) {
      final payload = jsonEncode({'message': txt});
      channel.sink.add(payload);
    }
  }

  void _internalClose() {
    timer.cancel();
    subscription.cancel();
    if (channel.sink != null && channel.closeCode == null) {
      channel.sink.close();
    }
    if (!controller.isClosed) {
      controller.close();
    }
  }
}

class PassengerChatListenerService {
  final List<StreamSubscription> _chatSubscriptions = [];
  bool _isInitialized = false;
  String? _currentUserEmail;

  Future<void> setup({
    required PassengerUnreadMessagesProvider unreadProvider,
    required Box<AppNotification> notificationsBox,
    required Box<String> timestampsBox,
    String? loggedInUserEmailParam,
  }) async {
    if (_isInitialized) return;

    // Obter email do usuário logado
    if (loggedInUserEmailParam?.isNotEmpty ?? false) {
      _currentUserEmail = loggedInUserEmailParam!.toLowerCase().trim();
    } else {
      final _secureStorage = FlutterSecureStorage();  // Usar Flutter Secure Storage
      final userEmail = await _secureStorage.read(key: 'user_email');
      _currentUserEmail = userEmail?.toLowerCase().trim();
      if (_currentUserEmail == null) {
        debugPrint(
            "[PassengerChatListenerService] Email não encontrado. Abortando setup.");
        return;
      }
    }

    // Sincronizar contagem inicial do Hive para unreadProvider
    Map<int, int> counts = {};
    for (var n in notificationsBox.values) {
      if (!n.isRead && n.payload?['travel_id'] != null) {
        final travelId = n.payload!['travel_id'] as int;
        counts[travelId] = (counts[travelId] ?? 0) + 1;
      }
    }
    unreadProvider.setAllUnreadCounts(counts);

    // Abrir conexões ativas para viagens
    await PassengerChatManager.openAllActive();

    final history = await HistoryService.getTravelHistory();
    if (history == null || history.isEmpty) {
      _isInitialized = true;
      return;
    }

    history.sort((a, b) {
      DateTime? dateA = DateTime.tryParse(a['start_date'] ?? '');
      DateTime? dateB = DateTime.tryParse(b['start_date'] ?? '');
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;
      return dateB.compareTo(dateA);
    });

    final cutoff = DateTime.now().subtract(const Duration(hours: 48));

    for (var trip in history) {
      final travelId = trip['travel_id'] as int?;
      if (travelId == null) continue;

      final driverName = trip['driver_name'] ?? 'Chat da Viagem #$travelId';
      final startDateStr = trip['start_date'];
      final tripStart =
          startDateStr != null ? DateTime.tryParse(startDateStr) : null;
      if (tripStart == null || tripStart.isBefore(cutoff)) continue;

      // Sincronizar histórico via API REST
      final chatHistory = await ChatHistoryService.fetchHistory(travelId) ?? [];
      final lastProcessedStr = timestampsBox.get(travelId.toString());
      final lastProcessed = lastProcessedStr != null
          ? DateTime.parse(lastProcessedStr)
          : DateTime.fromMillisecondsSinceEpoch(0);
      DateTime latestTimestampBatch = lastProcessed;

      for (var msg in chatHistory) {
        if (msg.timestamp.isAfter(lastProcessed)) {
          final isSelf = msg.senderId != null &&
              msg.senderId!.toLowerCase() == _currentUserEmail;
          if (!isSelf) {
            final notification = AppNotification(
              id: "${msg.timestamp.millisecondsSinceEpoch}_hist_sync_$travelId",
              title: "$driverName (Viagem #$travelId)",
              body: msg.text,
              timestamp: msg.timestamp,
              type: 'chat_history_sync',
              payload: {
                'travel_id': travelId,
                'sender_raw_id': msg.senderId,
                'driver_name': driverName,
              },
              isRead: false,
            );
            await notificationsBox.put(notification.id, notification);
            unreadProvider.incrementUnreadCount(travelId);
            if (msg.timestamp.isAfter(latestTimestampBatch)) {
              latestTimestampBatch = msg.timestamp;
            }
          }
        }
      }

      if (latestTimestampBatch.isAfter(lastProcessed)) {
        await timestampsBox.put(
            travelId.toString(), latestTimestampBatch.toIso8601String());
      }

      // Abrir stream websocket para mensagens novas
      try {
        var sub = PassengerChatManager.streamFor(travelId).listen(
          (chatMessageString) {
            Map<String, dynamic>? data;
            try {
              data = chatMessageString.trim().startsWith('{')
                  ? jsonDecode(chatMessageString)
                  : null;
            } catch (_) {
              data = null;
            }

            final senderEmail =
                (data?['user'] ?? '').toString().toLowerCase().trim();
            final messageText = data?['message'] ?? chatMessageString;
            if (senderEmail == _currentUserEmail)
              return; // Ignorar mensagens próprias

            unreadProvider.incrementUnreadCount(travelId);

            bool showNotification = true;
            if (unreadProvider.openedChatSheetId == travelId)
              showNotification = false;
            if (unreadProvider.focusedTripPageId != null &&
                unreadProvider.focusedTripPageId != travelId)
              showNotification = false;

            if (showNotification) {
              NotificationService.showNotification(
                id: travelId,
                title: "$driverName (Viagem #$travelId)",
                body: messageText,
                payload: '{"type": "chat_passenger", "travel_id": $travelId}',
                channelId: 'passenger_chat_messages',
                channelName: 'Mensagens de Viagem (Passageiro)',
                channelDescription:
                    'Notificações de mensagens de motoristas durante viagens.',
                threadIdentifier: "chat_passenger_$travelId",
              );
            }
          },
        );
        _chatSubscriptions.add(sub);
      } catch (e) {
        debugPrint(
            "[PassengerChatListenerService] Erro ao abrir stream para #$travelId: $e");
      }
    }

    _isInitialized = true;
    debugPrint("[PassengerChatListenerService] Setup concluído.");
  }

  void dispose() {
    for (var sub in _chatSubscriptions) {
      sub.cancel();
    }
    _chatSubscriptions.clear();
    _isInitialized = false;
    _currentUserEmail = null;
  }
}
