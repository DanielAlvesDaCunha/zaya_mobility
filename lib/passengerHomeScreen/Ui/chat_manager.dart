import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:syt/enterScreen/data/service/TokenService.dart';
import 'package:syt/historyTrips/data/service/HistoryService.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class PassengerChatManager {
  static const _host = 'empresas.syt.pt'; // Mantenha o mesmo host
  static final Map<int, _ChatEntry> _entries = {};
  static final Set<int> _openingInProgress = {};

  static Future<void> openAllActive() async {
    debugPrint('[PassengerChatManager] Iniciando openAllActive para chats de histórico do PASSAGEIRO...');
    final history = await HistoryService.getTravelHistory() ?? [];
    debugPrint('[PassengerChatManager] Histórico do PASSAGEIRO recebido com ${history.length} viagens.');

    for (var t in history) {
      final id = t['travel_id'] as int;
      final String? startDateString = t['start_date'] as String?;
      // Opcional: Nome para identificação no chat/notificação
      // final String? counterpartName = t['driver_name'] as String?;

      if (startDateString == null) {
        debugPrint('[PassengerChatManager] Viagem #$id (PASSAGEIRO) não possui "start_date". Impossível determinar validade do chat.');
        continue;
      }

      final DateTime? tripStartTime = DateTime.tryParse(startDateString);
      if (tripStartTime == null) {
        debugPrint('[PassengerChatManager] Falha ao parsear start_date ("$startDateString") para viagem #$id (PASSAGEIRO).');
        continue;
      }

      final DateTime chatShouldExpireTime = tripStartTime.add(const Duration(hours: 24));

      if (DateTime.now().isBefore(chatShouldExpireTime)) {
        debugPrint('[PassengerChatManager] Chat para viagem #$id (PASSAGEIRO) (iniciada em $tripStartTime, expira em $chatShouldExpireTime) é elegível. Tentando _open...');
        // Poderia passar o counterpartName para _open se for usado no _ChatEntry ou logs
        await _open(id, tripStartTime);
      } else {
        debugPrint('[PassengerChatManager] Chat para viagem #$id (PASSAGEIRO) (iniciada em $tripStartTime, expira em $chatShouldExpireTime) JÁ EXPIROU. Não abrindo.');
      }
    }
    debugPrint('[PassengerChatManager] openAllActive para chats de histórico do PASSAGEIRO concluído.');
  }

  static Future<void> ensureChatConnectionForTrip(int travelId, DateTime tripStartTime) async {
    debugPrint('[PassengerChatManager] Solicitado ensureChatConnectionForTrip para #$travelId (PASSAGEIRO) (início: $tripStartTime)');
    final DateTime chatShouldExpireTime = tripStartTime.add(const Duration(hours: 24));

    if (DateTime.now().isBefore(chatShouldExpireTime)) {
      await _open(travelId, tripStartTime);
    } else {
      debugPrint('[PassengerChatManager ensureChatConnectionForTrip] Chat para #$travelId (PASSAGEIRO) (início: $tripStartTime) já expirou. Não abrindo.');
    }
  }

  static Future<void> _open(int travelId, DateTime tripStartTime) async {
    if (_entries.containsKey(travelId) || _openingInProgress.contains(travelId)) {
      return;
    }
    _openingInProgress.add(travelId);

    final DateTime connectionExpiryTime = tripStartTime.add(const Duration(hours: 24));
    final Duration timerDuration = connectionExpiryTime.difference(DateTime.now());

    if (timerDuration.isNegative) {
      debugPrint('[PassengerChatManager _open] Para viagem #$travelId (PASSAGEIRO) (iniciada $tripStartTime): As 24h de validade do chat (até $connectionExpiryTime) já passaram. Não abrindo conexão.');
      _openingInProgress.remove(travelId);
      return;
    }

    // TODO: Certifique-se que TokenService.getToken() retorna o token do PASSAGEIRO
    final jwt = await TokenService.getToken();
    if (jwt == null) {
      debugPrint('[PassengerChatManager _open] Sem JWT para #$travelId (PASSAGEIRO). Cancelando abertura.');
      _openingInProgress.remove(travelId);
      return;
    }

    final uri = Uri(
      scheme: 'wss',
      host: _host,
      path: '/ws/chat/$travelId/', // Assumindo que o path é o mesmo para ambos
      queryParameters: {'token': jwt}, // O token identificará o usuário como passageiro
    );
    debugPrint('[PassengerChatManager _open] ↗ Conectando #$travelId (PASSAGEIRO, iniciada $tripStartTime). Expiração do chat em $connectionExpiryTime.');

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
      StreamSubscription? channelActualSubscription;

      final entryTimer = Timer(timerDuration, () {
        debugPrint('[PassengerChatManager _open] ⏰ Timer (24h desde início da corrida $tripStartTime) expirou para #$travelId (PASSAGEIRO). Fechando conexão.');
        close(travelId);
      });

      channelActualSubscription = channel.stream.cast<String>().listen(
        (raw) {
          debugPrint('[PassengerChatManager _open] 📩 Raw message received for #$travelId (PASSAGEIRO): $raw');
          try {
            final m = jsonDecode(raw) as Map<String, dynamic>?;
            if (m != null && m.containsKey('message')) {
              final msg = m['message'] as String;
              // IMPORTANTE: O backend idealmente não enviaria ao passageiro as mensagens
              // que ele mesmo enviou. Se enviar, você pode precisar filtrar aqui
              // com base em um 'sender_id' ou 'sender_type' no JSON `m`.
              // Por ora, assume-se que a mensagem recebida é do motorista.
              debugPrint('[PassengerChatManager _open] 🗣️ Processado e adicionando ao controller para #$travelId (PASSAGEIRO): "$msg" (Listeners: ${controller.hasListener})');
              if (!controller.isClosed) {
                controller.add(msg);
              }
            } else {
               debugPrint('[PassengerChatManager _open] ⚠️ Mensagem para #$travelId (PASSAGEIRO) é JSON mas falta "message" ou é nulo. Raw: $raw');
            }
          } catch (e) {
            debugPrint('[PassengerChatManager _open] ❌ Falha ao decodificar JSON para #$travelId (PASSAGEIRO). Erro: $e. Raw: $raw');
          }
        },
        onError: (e) {
          debugPrint('[PassengerChatManager _open] ❌ Erro no WebSocket para #$travelId (PASSAGEIRO): $e. Fechando e limpando.');
          close(travelId);
        },
        onDone: () {
          debugPrint('[PassengerChatManager _open] 🏁 Stream do WebSocket para #$travelId (PASSAGEIRO) concluído. Garantindo que _ChatEntry seja fechado.');
          close(travelId);
        },
      );

      _entries[travelId] = _ChatEntry(
        channel: channel,
        subscription: channelActualSubscription,
        controller: controller,
        timer: entryTimer,
      );
      debugPrint('[PassengerChatManager _open] ✅ Conexão aberta para #$travelId (PASSAGEIRO, iniciada $tripStartTime). Auto-fechamento programado para $connectionExpiryTime.');

    } catch (e) {
      debugPrint('[PassengerChatManager _open] ❌ Exceção ao tentar conectar WebSocket para #$travelId (PASSAGEIRO): $e');
    } finally {
      _openingInProgress.remove(travelId);
    }
  }

  static Stream<String> streamFor(int travelId) {
    final entry = _entries[travelId];
    if (entry == null) {
      throw StateError('Chat (PASSAGEIRO) for travelId $travelId is not currently open or managed by PassengerChatManager.');
    }
    return entry.messages;
  }

  static Future<void> sendMessage(int travelId, String text) async {
    final entry = _entries[travelId];
    if (entry == null) {
      throw StateError('Chat (PASSAGEIRO) for travelId $travelId is not open. Cannot send message.');
    }
    // O backend saberá que é o passageiro pelo token JWT na conexão.
    entry.send(text);
  }

  static void close(int travelId) {
    debugPrint('[PassengerChatManager close] Solicitando fechamento para #$travelId (PASSAGEIRO).');
    final entry = _entries.remove(travelId);
    if (entry == null) {
      return;
    }
    entry._internalClose();
    debugPrint('[PassengerChatManager close] 📴 Conexão e recursos para #$travelId (PASSAGEIRO) FECHADOS.');
  }

  static Future<void> closeAll() async {
    debugPrint('[PassengerChatManager closeAll] Solicitando fechamento de TODAS as conexões (PASSAGEIRO).');
    final ids = _entries.keys.toList();
    for (var id in ids) {
      close(id);
    }
    debugPrint('[PassengerChatManager closeAll] Todas as conexões (PASSAGEIRO) foram solicitadas para fechamento.');
  }
}

// _ChatEntry é idêntica à do DriverChatManager, apenas os logs podem ser ajustados se desejado.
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
       debugPrint('[_ChatEntry sendMessage - PASSAGEIRO CHANNEL] Enviando: $payload');
    } else {
      debugPrint('[_ChatEntry sendMessage - PASSAGEIRO CHANNEL] Sink para o chat está fechado ou nulo. Não é possível enviar mensagem.');
    }
  }

  void _internalClose() {
    debugPrint('[_ChatEntry _internalClose - PASSAGEIRO CHANNEL] Iniciando fechamento interno...');
    timer.cancel();
    subscription.cancel();
    if (channel.sink != null && channel.closeCode == null) {
      channel.sink.close().catchError((e) {
          debugPrint('[_ChatEntry _internalClose - PASSAGEIRO CHANNEL] Erro ao fechar o sink do canal: $e');
      });
    }
    if (!controller.isClosed) {
      controller.close();
    }
    debugPrint('[_ChatEntry _internalClose - PASSAGEIRO CHANNEL] Fechamento interno concluído.');
  }
}