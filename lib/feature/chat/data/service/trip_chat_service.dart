// lib/chat/data/service/ChatService.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:syt/universalServices/token_service.dart';

class TripChatManager {
  static const _host = 'empresas.syt.pt';

  /// id da viagem que a tela quer usar *antes* de chamar `connect()`
  static int? travelId;

  /// id da viagem que está efetivamente conectado no momento
  static int? _activeTravelId;

  static late int currentUserId; // (definido no login)

  static WebSocketChannel? _channel;
  static Stream<String>? _messages;

  /* ------------------------------------------------------------------ */
  /* SOCKET                                */
  /* ------------------------------------------------------------------ */

  /// Abre (ou reabre) o WebSocket para o `travelId` definido acima.
  static Future<void> connect() async {
    if (travelId == null) {
      throw StateError('ChatService.travelId não foi definido.');
    }

    // Já existe conexão ativa?
    if (_channel != null) {
      // …e é para o mesmo travelId? então reaproveita.
      if (_activeTravelId == travelId) return;

      // …é para outro travelId → fecha e reconecta.
    }

    // ✅ CORREÇÃO APLICADA AQUI
    // Usamos o método que garante um token válido antes de conectar.
    final jwt = await TokenService.getFreshAccessToken();
    if (jwt == null) {
      throw StateError('Token JWT não disponível.');
    }

    final uri = Uri(
      scheme: 'wss',
      host: _host,
      path: '/ws/chat/${travelId!}/',
      queryParameters: {'token': jwt},
    );
    debugPrint('[ChatService] ↗ Conectando a $uri');

    _channel = IOWebSocketChannel.connect(
      uri.toString(),
      headers: {
        'Authorization': 'Bearer $jwt',
        'Origin': 'https://$_host',
      },
    );

    _activeTravelId = travelId; // ← guarda id realmente conectado

    // Broadcast só com mensagens JSON válidas e com campo "message"
    _messages = _channel!.stream
        .cast<String>()
        .map<Map<String, dynamic>?>((raw) {
          try {
            return jsonDecode(raw) as Map<String, dynamic>;
          } catch (_) {
            return null;
          }
        })
        .where((msg) => msg != null && msg!.containsKey('message'))
        .map((msg) => msg!['message'] as String)
        .asBroadcastStream();

    debugPrint('[ChatService] ✅ WS conectado e broadcast pronto.');
  }

  /// Stream já filtrada com o texto das mensagens
  static Stream<String> get messages {
    if (_messages == null) {
      throw StateError('Chame connect() antes de acessar messages');
    }
    return _messages!;
  }

  /// Envia `{ "message": text }` ao servidor
  static Future<void> sendMessage(String text) async {
    if (_channel == null) await connect();
    final payload = jsonEncode({'message': text});
    debugPrint('[ChatService] ↘ ENVIANDO: $payload');
    _channel!.sink.add(payload);
  }

  /// Fecha o canal atual
  static void disconnect() {
    if (_channel == null) return;
    debugPrint('[ChatService] ↙ Desconectando WS...');
    _channel!.sink.close();
    _channel = null;
    _messages = null;
    _activeTravelId = null;
    debugPrint('[ChatService] 📴 WS desconectado.');
  }
}
