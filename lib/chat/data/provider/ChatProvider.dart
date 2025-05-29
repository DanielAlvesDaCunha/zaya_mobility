// lib/chat/data/provider/chat_provider.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/chat/data/models/ChatModel.dart';
import 'package:syt/chat/data/service/ChatService.dart';
import 'package:syt/chat/data/service/HistoryChatService.dart';

class ChatProvider extends ChangeNotifier {
  static final Map<int, List<ChatMessage>> _cache = {};

  int? _travelId;
  List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  StreamSubscription<String>? _sub;
  final Set<String> _pendingTexts = {};

  Future<void> init(int travelId) async {
    if (_travelId == travelId) return;
    _travelId = travelId;

    // 1) carrega cache + limpa pending
    _messages = _cache.putIfAbsent(travelId, () => []);
    _pendingTexts.clear();
    notifyListeners();

    // 2) busca histórico do back-end
    final history = await ChatHistoryService.fetchHistory(travelId);
    _messages.addAll(history);
    // opcional: ordenar por timestamp, se quiser garantir ordem cronológica
    _messages.sort((a, b) {
      final ta = a.timestamp?.millisecondsSinceEpoch ?? 0;
      final tb = b.timestamp?.millisecondsSinceEpoch ?? 0;
      return ta.compareTo(tb);
    });

    // atualiza cache e notifica
    _cache[travelId] = _messages;
    notifyListeners();

    // 3) abre WS
    ChatService.travelId = travelId;
    await ChatService.connect();

    // 4) passa a ouvir o stream
    _sub?.cancel();
    _sub = ChatService.messages.listen(
      _onWsMessage,
      onError: (e) => debugPrint('WS error: $e'),
    );
  }

  Future<void> send(String text) async {
    final msg = text.trim();
    if (msg.isEmpty || _travelId == null) return;

    _pendingTexts.add(msg);
    _addMessage(ChatMessage(text: msg, isDriver: true));

    try {
      await ChatService.sendMessage(msg);
    } catch (e) {
      _pendingTexts.remove(msg);
      debugPrint('Erro ao enviar: $e');
    }
  }

  void _onWsMessage(String raw) {
    final incoming = raw.trim();
    if (_pendingTexts.remove(incoming)) return; // eco enviado por nós
    _addMessage(ChatMessage(text: incoming, isDriver: false));
  }

  void _addMessage(ChatMessage msg) {
    _messages.add(msg);
    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    ChatService.disconnect();
    super.dispose();
  }
}
