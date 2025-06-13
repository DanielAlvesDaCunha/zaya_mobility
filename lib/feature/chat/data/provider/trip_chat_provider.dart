import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:syt/feature/chat/data/models/chat_model.dart';
import 'package:syt/feature/chat/data/provider/chat_manager.dart';
import 'package:syt/feature/chat/data/service/history_chat_service.dart';
import 'package:syt/notifications/data/models/message_payload.dart';
import 'package:syt/universalServices/TokenService.dart';

class ChatProvider extends ChangeNotifier {
  int? _travelId;
  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  StreamSubscription<ChatMessagePayload>? _sub;
  final Set<String> _pendingTexts = {};

  String? _loggedInUserEmail;
  ChatProvider() {
  PassengerChatManager.onReconnected.listen((travelId) {
    if (_travelId == travelId) {
      debugPrint('[PassengerChatProvider] Detectado reconnect para #$travelId. Recriando listener...');
      _recreateListener();
    }
  });
}
  Future<void> _fetchLoggedInUserEmail() async {
    try {
      _loggedInUserEmail = await TokenService.getLoggedInUserEmail();
      if (_loggedInUserEmail == null) {
        debugPrint("[PassengerChatProvider] Não foi possível obter email do usuário.");
      }
    } catch (e) {
      debugPrint("[PassengerChatProvider] Erro ao obter email: $e");
    }
  }

  Future<void> init(int travelId) async {
    if (_travelId == travelId && _sub != null) {
      if (_loggedInUserEmail == null) {
        await _fetchLoggedInUserEmail();
      }
      debugPrint("[PassengerChatProvider] init: Já inicializado para travelId #$travelId.");
      return;
    }

    _travelId = travelId;
    _messages.clear();
    _pendingTexts.clear();

    await _fetchLoggedInUserEmail();

    final history = await ChatHistoryService.fetchHistory(travelId);
    if (history != null) {
      _messages.addAll(history);
      _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    notifyListeners();

    // Abre todas conexões ativas ou garanta que chat do travelId esteja aberto
    await PassengerChatManager.openAllActive();

    await _recreateListener();
  }

  Future<void> _recreateListener() async {
    await _sub?.cancel();

    if (_travelId == null) {
      debugPrint("[PassengerChatProvider] _recreateListener: travelId é null, não cria listener.");
      return;
    }

    try {
      _sub = PassengerChatManager.streamFor(_travelId!)
          .map<ChatMessagePayload>((rawString) {
            final Map<String, dynamic> json = jsonDecode(rawString);
            String? senderId = json['user'] as String?;
            return ChatMessagePayload.fromWebSocketJson(json, senderId);
          })
          .listen(
            _onMessage,
            onError: (error) => debugPrint("[PassengerChatProvider] Erro stream: $error"),
            onDone: () => debugPrint("[PassengerChatProvider] Stream para #$_travelId concluído."),
          );
      debugPrint("[PassengerChatProvider] Listener configurado para #$_travelId.");
    } catch (e) {
      debugPrint("[PassengerChatProvider] EXCEÇÃO ao configurar listener para #$_travelId: $e");
    }
  }

  Future<void> send(String text) async {
  final msg = text.trim();
  if (msg.isEmpty || _travelId == null) return;

  if (!PassengerChatManager.isChatOpen(_travelId!)) {
    debugPrint("[PassengerChatProvider] Chat para #$_travelId não aberto. Tentando abrir...");
    // Aqui você pode chamar PassengerChatManager.openChat(travelId, tripStartTime) se tiver a data de início
    debugPrint("[PassengerChatProvider] Por enquanto não enviando, conexão ainda não pronta.");
    return;
  }

  if (!_pendingTexts.contains(msg)) {
    _pendingTexts.add(msg);
    _addMessage(ChatMessage(text: msg, isDriver: true, timestamp: DateTime.now()));

    try {
      await PassengerChatManager.sendMessage(_travelId!, msg);
      debugPrint("[PassengerChatProvider] Mensagem enviada para #$_travelId");
    } catch (e) {
      debugPrint("[PassengerChatProvider] Erro ao enviar mensagem: $e");
      _pendingTexts.remove(msg);  // Remove it in case of failure.
      notifyListeners();
    }
  }
}


  void _onMessage(ChatMessagePayload payload) {
    final incomingText = payload.text.trim();
    final senderId = payload.senderId?.toLowerCase();

    if (_pendingTexts.remove(incomingText)) {
      debugPrint("[PassengerChatProvider] Eco recebido: $incomingText removido do pending.");
      return;
    }

    bool fromSelf = (_loggedInUserEmail != null && senderId == _loggedInUserEmail?.toLowerCase());

    _addMessage(ChatMessage(
      text: incomingText,
      isDriver: fromSelf,
      timestamp: payload.timestamp ?? DateTime.now(),
      senderId: senderId,
    ));
  }

  void _addMessage(ChatMessage msg) {
    _messages.add(msg);
    _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    _travelId = null;
    _loggedInUserEmail = null;
    super.dispose();
  }
}
