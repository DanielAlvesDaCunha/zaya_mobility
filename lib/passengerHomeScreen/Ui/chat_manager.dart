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
    debugPrint(
        '[PassengerChatManager] Iniciando openAllActive para chats de histórico do PASSAGEIRO...');
    final history = await HistoryService.getTravelHistory() ?? [];
    debugPrint(
        '[PassengerChatManager] Histórico do PASSAGEIRO recebido com ${history.length} viagens.');

    for (var t in history) {
      final id = t['travel_id'] as int;
      final String? startDateString = t['start_date'] as String?;

      if (startDateString == null) {
        debugPrint(
            '[PassengerChatManager] Viagem #$id (PASSAGEIRO) não possui "start_date". Impossível determinar validade do chat.');
        continue;
      }

      final DateTime? tripStartTime = DateTime.tryParse(startDateString);
      if (tripStartTime == null) {
        debugPrint(
            '[PassengerChatManager] Falha ao parsear start_date ("$startDateString") para viagem #$id (PASSAGEIRO).');
        continue;
      }

      final DateTime chatShouldExpireTime =
          tripStartTime.add(const Duration(hours: 48));

      if (DateTime.now().isBefore(chatShouldExpireTime)) {
        debugPrint(
            '[PassengerChatManager] Chat para viagem #$id (PASSAGEIRO) (iniciada em $tripStartTime, expira em $chatShouldExpireTime) é elegível. Tentando _open...');
        await _open(id, tripStartTime);
      } else {
        debugPrint(
            '[PassengerChatManager] Chat para viagem #$id (PASSAGEIRO) (iniciada em $tripStartTime, expira em $chatShouldExpireTime) JÁ EXPIROU. Não abrindo.');
      }
    }
    debugPrint(
        '[PassengerChatManager] openAllActive para chats de histórico do PASSAGEIRO concluído.');
  }

  static Future<void> ensureChatConnectionForTrip(
      int travelId, DateTime tripStartTime) async {
    debugPrint(
        '[PassengerChatManager] Solicitado ensureChatConnectionForTrip para #$travelId (PASSAGEIRO) (início: $tripStartTime)');
    final DateTime chatShouldExpireTime =
        tripStartTime.add(const Duration(hours: 48));

    if (DateTime.now().isBefore(chatShouldExpireTime)) {
      await _open(travelId, tripStartTime);
    } else {
      debugPrint(
          '[PassengerChatManager ensureChatConnectionForTrip] Chat para #$travelId (PASSAGEIRO) (início: $tripStartTime) já expirou. Não abrindo.');
    }
  }

  static Future<void> _open(int travelId, DateTime tripStartTime) async {
    if (_entries.containsKey(travelId) ||
        _openingInProgress.contains(travelId)) {
      return;
    }
    _openingInProgress.add(travelId);

    final DateTime connectionExpiryTime =
        tripStartTime.add(const Duration(hours: 48));
    final Duration timerDuration = connectionExpiryTime.difference(DateTime.now());

    if (timerDuration.isNegative) {
      debugPrint(
          '[PassengerChatManager _open] Para viagem #$travelId (PASSAGEIRO) (iniciada $tripStartTime): As 48h de validade do chat (até $connectionExpiryTime) já passaram. Não abrindo conexão.');
      _openingInProgress.remove(travelId);
      return;
    }

    // TODO: Certifique-se que TokenService.getToken() retorna o token do PASSAGEIRO
    final jwt = await TokenService.getToken();
    if (jwt == null) {
      debugPrint(
          '[PassengerChatManager _open] Sem JWT para #$travelId (PASSAGEIRO). Cancelando abertura.');
      _openingInProgress.remove(travelId);
      return;
    }
    // Se precisar, adicione um debugPrint aqui para confirmar o token:
    // debugPrint('[PassengerChatManager _open] Token JWT para #$travelId (PASSAGEIRO): $jwt');


    final uri = Uri(
      scheme: 'wss',
      host: _host,
      path: '/ws/chat/$travelId/',
      queryParameters: {'token': jwt},
    );
    debugPrint(
        '[PassengerChatManager _open] ↗ Conectando #$travelId (PASSAGEIRO, iniciada $tripStartTime). Expiração do chat em $connectionExpiryTime.');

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
        debugPrint(
            '[PassengerChatManager _open] ⏰ Timer (48h desde início da corrida $tripStartTime) expirou para #$travelId (PASSAGEIRO). Fechando conexão.');
        close(travelId);
      });

      channelActualSubscription = channel.stream.cast<String>().listen(
        (raw) {
          debugPrint(
              '[PassengerChatManager _open] 📩 Raw message received for #$travelId (PASSAGEIRO): $raw');
          // Ação: Adicionar a string JSON 'raw' COMPLETA ao controller.
          // A UI (PassengerHomeScreen_ChatListener) fará o parse e a lógica de quem enviou.
          if (!controller.isClosed) {
            // Validação mínima para garantir que estamos passando algo que se parece com JSON
            // Seu listener na UI já faz startsWith('{'), então isso é um pouco redundante mas seguro.
            if (raw.trim().startsWith('{') && raw.trim().endsWith('}')) {
              debugPrint(
                  '[PassengerChatManager _open] 🗣️ Adicionando JSON RAW ao controller para #$travelId (PASSAGEIRO): "$raw" (Listeners: ${controller.hasListener})');
              controller.add(raw); // <<<<=============== ALTERAÇÃO CHAVE ===============<<<<
            } else {
              debugPrint(
                  '[PassengerChatManager _open] ⚠️ Raw message for #$travelId (PASSAGEIRO) não parece ser um JSON completo. Raw: $raw. Verifique o formato ou decida como tratar.');
              // Se você ainda quiser passar mensagens que não são JSON (improvável para seu caso):
              // controller.add(raw);
            }
          } else {
            debugPrint('[PassengerChatManager _open] Controller para #$travelId (PASSAGEIRO) está fechado. Não adicionando mensagem.');
          }
        },
        onError: (e) {
          debugPrint(
              '[PassengerChatManager _open] ❌ Erro no WebSocket para #$travelId (PASSAGEIRO): $e. Fechando e limpando.');
          close(travelId);
        },
        onDone: () {
          debugPrint(
              '[PassengerChatManager _open] 🏁 Stream do WebSocket para #$travelId (PASSAGEIRO) concluído. Garantindo que _ChatEntry seja fechado.');
          close(travelId);
        },
      );

      _entries[travelId] = _ChatEntry(
        channel: channel,
        subscription: channelActualSubscription,
        controller: controller,
        timer: entryTimer,
      );
      debugPrint(
          '[PassengerChatManager _open] ✅ Conexão aberta para #$travelId (PASSAGEIRO, iniciada $tripStartTime). Auto-fechamento programado para $connectionExpiryTime.');
    } catch (e) {
      debugPrint(
          '[PassengerChatManager _open] ❌ Exceção ao tentar conectar WebSocket para #$travelId (PASSAGEIRO): $e');
    } finally {
      _openingInProgress.remove(travelId);
    }
  }

  static Stream<String> streamFor(int travelId) {
    final entry = _entries[travelId];
    if (entry == null) {
      throw StateError(
          'Chat (PASSAGEIRO) for travelId $travelId is not currently open or managed by PassengerChatManager.');
    }
    return entry.messages;
  }

  static Future<void> sendMessage(int travelId, String text) async {
    final entry = _entries[travelId];
    if (entry == null) {
      throw StateError(
          'Chat (PASSAGEIRO) for travelId $travelId is not open. Cannot send message.');
    }
    entry.send(text);
  }

  static void close(int travelId) {
    debugPrint(
        '[PassengerChatManager close] Solicitando fechamento para #$travelId (PASSAGEIRO).');
    final entry = _entries.remove(travelId);
    if (entry == null) {
      return;
    }
    entry._internalClose();
    debugPrint(
        '[PassengerChatManager close] 📴 Conexão e recursos para #$travelId (PASSAGEIRO) FECHADOS.');
  }

  static Future<void> closeAll() async {
    debugPrint(
        '[PassengerChatManager closeAll] Solicitando fechamento de TODAS as conexões (PASSAGEIRO).');
    final ids = _entries.keys.toList();
    for (var id in ids) {
      close(id);
    }
    debugPrint(
        '[PassengerChatManager closeAll] Todas as conexões (PASSAGEIRO) foram solicitadas para fechamento.');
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
      debugPrint(
          '[_ChatEntry sendMessage - PASSAGEIRO CHANNEL] Enviando: $payload');
    } else {
      debugPrint(
          '[_ChatEntry sendMessage - PASSAGEIRO CHANNEL] Sink para o chat está fechado ou nulo. Não é possível enviar mensagem.');
    }
  }

  void _internalClose() {
    debugPrint(
        '[_ChatEntry _internalClose - PASSAGEIRO CHANNEL] Iniciando fechamento interno...');
    timer.cancel();
    subscription.cancel();
    if (channel.sink != null && channel.closeCode == null) {
      channel.sink.close().catchError((e) {
        debugPrint(
            '[_ChatEntry _internalClose - PASSAGEIRO CHANNEL] Erro ao fechar o sink do canal: $e');
      });
    }
    if (!controller.isClosed) {
      controller.close();
    }
    debugPrint(
        '[_ChatEntry _internalClose - PASSAGEIRO CHANNEL] Fechamento interno concluído.');
  }
}