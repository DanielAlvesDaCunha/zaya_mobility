import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // Usando Flutter Secure Storage
import 'package:syt/feature/chat/data/service/history_chat_service.dart';
import 'package:syt/historyTrips/data/service/history_service.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/message_payload.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:syt/universalServices/token_service.dart';

class PassengerChatManager {
  static final StreamController<int> _onReconnectedController =
      StreamController<int>.broadcast();

  static Stream<int> get onReconnected => _onReconnectedController.stream;

  static const _host = 'empresas.syt.pt';
  static final Map<int, _ChatEntry> _entries = {};
  static final Set<int> _openingInProgress = {};
  static final StreamController<ChatMessagePayload> _allMessagesController =
      StreamController.broadcast();
  static Stream<ChatMessagePayload> get allMessagesStream =>
      _allMessagesController.stream;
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
    if (_entries.containsKey(travelId) ||
        _openingInProgress.contains(travelId)) {
      return;
    }

    _openingInProgress.add(travelId);

    final connectionExpiryTime = tripStartTime.add(const Duration(hours: 48));
    final timerDuration = connectionExpiryTime.difference(DateTime.now());

    if (timerDuration.isNegative) {
      _openingInProgress.remove(travelId);
      return;
    }

    // ✅ CORREÇÃO APLICADA AQUI
    // Usamos o novo método que garante um token válido antes de conectar.
    final jwt = await TokenService.getFreshAccessToken();
    if (jwt == null) {
      debugPrint('[PassengerChatManager] Não foi possível obter um token válido para o WebSocket.');
      _openingInProgress.remove(travelId);
      return;
    }

   final uri = Uri(
    scheme: 'wss',
    host: _host,
    port: 443, //  <-- ADICIONE ESTA LINHA
    path: '/ws/chat/$travelId/',
    queryParameters: {'token': jwt});

    try {
      final channel = IOWebSocketChannel.connect(
        uri.toString(),
        headers: {
          'Authorization': 'Bearer $jwt',
          'Origin': 'https://$_host',
        },
        pingInterval: const Duration(seconds: 30),
      );

      final controller = StreamController<ChatMessagePayload>.broadcast();
      final timer = Timer(timerDuration, () => close(travelId));

      void scheduleReconnect() {
        debugPrint(
            '[PassengerChatManager _open] Agendando reconexão para #$travelId em 5 segundos...');
        Future.delayed(const Duration(seconds: 5), () async {
          await _open(travelId, tripStartTime);
        });
      }

      final channelSub = channel.stream.listen(
        (raw) {
          try {
            final json = jsonDecode(raw) as Map<String, dynamic>?;
            if (json != null && json.containsKey('message')) {
              final payload = ChatMessagePayload.fromWebSocketJson(
                json,
                json['user'], 
                travelId,
              );

              if (!controller.isClosed) {
                controller.add(payload);
              }

              _allMessagesController.add(payload);
            }
          } catch (e) {
            debugPrint(
                '[PassengerChatManager] ❌ Falha ao processar JSON para #$travelId: $e');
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
      Future.delayed(
          const Duration(seconds: 5), () => _open(travelId, tripStartTime));
    } finally {
      _openingInProgress.remove(travelId);
    }
  }

  static Stream<ChatMessagePayload> streamFor(int travelId) {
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
  final StreamController<ChatMessagePayload> controller;
  final Timer timer;

  _ChatEntry({
    required this.channel,
    required this.subscription,
    required this.controller,
    required this.timer,
  });

  Stream<ChatMessagePayload> get messages => controller.stream;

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


