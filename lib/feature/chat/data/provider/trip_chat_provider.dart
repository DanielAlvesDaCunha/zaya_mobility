// /lib/feature/chat/data/provider/chat_provider.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:syt/feature/chat/data/models/chat_model.dart';
import 'package:syt/feature/chat/data/provider/chat_manager.dart';
import 'package:syt/feature/chat/data/service/history_chat_service.dart';
import 'package:syt/notifications/data/models/message_payload.dart';
import 'package:syt/universalServices/token_service.dart';

class ChatProvider extends ChangeNotifier {
  int? _travelId;
  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  StreamSubscription<ChatMessagePayload>? _messageSubscription;
  StreamSubscription<int>? _reconnectSubscription; // NOVO: Para gerenciar o listener de reconexão

  String? _loggedInUserEmail;

  ChatProvider() {
    // Salva a inscrição para poder cancelá-la depois
    _reconnectSubscription = PassengerChatManager.onReconnected.listen((travelId) {
      if (_travelId == travelId) {
        debugPrint('[PassengerChatProvider] Detectado reconnect para #$travelId. Recriando listener...');
        _recreateListener();
      }
    });
  }

  Future<void> _fetchLoggedInUserEmail() async {
    if (_loggedInUserEmail != null) return; // Evita buscas repetidas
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
    if (_travelId == travelId && _messageSubscription != null) {
      debugPrint("[PassengerChatProvider] init: Já inicializado para travelId #$travelId.");
      return;
    }

    _travelId = travelId;
    _messages.clear();

    await _fetchLoggedInUserEmail();

    final history = await ChatHistoryService.fetchHistory(travelId);
    if (history != null) {
      _messages.addAll(history);
      _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    notifyListeners();

    await PassengerChatManager.openAllActive();
    await _recreateListener();
  }

  Future<void> _recreateListener() async {
    await _messageSubscription?.cancel(); // Cancela o listener de mensagens anterior

    if (_travelId == null) return;

    try {
      // Salva a nova inscrição de mensagens
      _messageSubscription = PassengerChatManager.streamFor(_travelId!)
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

  // MÉTODO send() SIMPLIFICADO
  Future<void> send(String text) async {
    final msg = text.trim();
    if (msg.isEmpty || _travelId == null) return;

    if (!PassengerChatManager.isChatOpen(_travelId!)) {
      debugPrint("[PassengerChatProvider] Chat para #$_travelId não aberto.");
      // Opcional: Adicionar uma mensagem de erro para o usuário
      return;
    }

    // REMOVIDO: a lógica de _pendingTexts e a chamada _addMessage otimista.
    try {
      await PassengerChatManager.sendMessage(_travelId!, msg);
      debugPrint("[PassengerChatProvider] Mensagem enviada para #$_travelId");
    } catch (e) {
      debugPrint("[PassengerChatProvider] Erro ao enviar mensagem: $e");
      // Opcional: Notificar a UI que o envio falhou.
    }
  }

  // MÉTODO _onMessage() SIMPLIFICADO
  void _onMessage(ChatMessagePayload payload) {
    // REMOVIDA: A verificação de _pendingTexts.
    final senderId = payload.senderId?.toLowerCase();

    // Determina se a mensagem foi enviada pelo próprio usuário
    final bool fromSelf = (_loggedInUserEmail != null && senderId == _loggedInUserEmail?.toLowerCase());

    // Adiciona a mensagem recebida (seja um eco ou do outro usuário)
    _addMessage(ChatMessage(
      text: payload.text.trim(),
      isDriver: fromSelf, // O ideal seria renomear 'isDriver' para 'isSentByMe'
      timestamp: payload.timestamp ?? DateTime.now(),
      senderId: senderId,
    ));
  }

  void _addMessage(ChatMessage msg) {
    // Segurança extra: Evita adicionar mensagens duplicadas exatas que chegam muito rápido
    if (_messages.any((m) => m.text == msg.text && m.timestamp == msg.timestamp && m.senderId == msg.senderId)) {
        return;
    }
    
    _messages.add(msg);
    _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    notifyListeners();
  }

  // MÉTODO dispose() ATUALIZADO
  @override
  Future<void> dispose() async {
    debugPrint('[PassengerChatProvider] dispose() chamado para #$_travelId');
    await _messageSubscription?.cancel(); // Cancela listener de mensagens
    await _reconnectSubscription?.cancel(); // NOVO: Cancela listener de reconexão
    _travelId = null;
    super.dispose();
  }
}