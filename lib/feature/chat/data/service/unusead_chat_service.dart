// import 'dart:async';
// import 'dart:convert';
// import 'package:flutter/foundation.dart';
// import 'package:web_socket_channel/io.dart';
// import 'package:web_socket_channel/web_socket_channel.dart';
// import 'package:syt/universalServices/TokenService.dart';

// /// Serviço de chat específico para Passageiro.
// /// Garante múltiplos sockets abertos simultaneamente e auto-desconexão após 24h.
// class PassengerChatService {
//   static const _host = 'empresas.syt.pt';
//   static late int currentUserId;  // deve ser setado no login do passageiro

//   // Mapa de travelId para canal e stream
//   static final Map<int, WebSocketChannel> _channels = {};
//   static final Map<int, Stream<String>>  _messages = {};

//   /// Abre (se não existir) o socket para a [travelId]
//   static Future<void> connect(int travelId) async {
//     if (_channels.containsKey(travelId)) return;

//     final jwt = await TokenService.getToken();
//     if (jwt == null) throw StateError('Token JWT não disponível.');

//     final uri = Uri(
//       scheme: 'wss', host: _host,
//       path: '/ws/chat/$travelId/',
//       queryParameters: {'token': jwt},
//     );
//     debugPrint('[PassengerChat] ↗ Conectando $uri');

//     final channel = IOWebSocketChannel.connect(
//       uri.toString(),
//       headers: {
//         'Authorization': 'Bearer $jwt',
//         'Origin': 'https://$_host',
//       },
//     );

//     // Filtra mensagens JSON válidas com chave 'message'
//     final stream = channel.stream
//       .cast<String>()
//       .map<Map<String, dynamic>?>((raw) {
//         try { return jsonDecode(raw) as Map<String, dynamic>; }
//         catch (_) { return null; }
//       })
//       .where((m) => m != null && m.containsKey('message'))
//       .map((m) => m!['message'] as String)
//       .asBroadcastStream();

//     _channels[travelId] = channel;
//     _messages[travelId] = stream;

//     debugPrint('[PassengerChat] ✅ Conectado em $travelId');
//   }

//   /// Obtém o stream de mensagens para [travelId]
//   static Stream<String> messages(int travelId) {
//     final m = _messages[travelId];
//     if (m == null) throw StateError('Chame connect($travelId) primeiro.');
//     return m;
//   }

//   /// Envia uma mensagem de texto para o socket de [travelId]
//   static Future<void> sendMessage(int travelId, String text) async {
//     if (!_channels.containsKey(travelId)) await connect(travelId);
//     final payload = jsonEncode({'message': text});
//     debugPrint('[PassengerChat] ↘ Enviando p/$travelId: $payload');
//     _channels[travelId]!.sink.add(payload);
//   }

//   /// Agenda desconexão automática em [expiresAt]
//   static void scheduleAutoDisconnect(int travelId, DateTime expiresAt) {
//     final delay = expiresAt.difference(DateTime.now());
//     if (delay.isNegative) {
//       disconnect(travelId);
//       return;
//     }
//     Timer(delay, () => disconnect(travelId));
//     debugPrint('[PassengerChat] ⏱️ Auto-disconnect $travelId em $expiresAt');
//   }

//   /// Fecha o socket para [travelId]
//   static void disconnect(int travelId) {
//     final channel = _channels.remove(travelId);
//     if (channel == null) return;
//     debugPrint('[PassengerChat] ↙ Desconectando $travelId');
//     channel.sink.close();
//     _messages.remove(travelId);
//     debugPrint('[PassengerChat] 📴 Desconectado $travelId');
//   }

//   /// Fecha todos os sockets abertos
//   static void disconnectAll() {
//     for (final id in _channels.keys.toList()) {
//       disconnect(id);
//     }
//   }
// }
