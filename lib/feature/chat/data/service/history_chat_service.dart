import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';  // Usando Flutter Secure Storage
import 'package:http/http.dart' as http;
import 'package:syt/feature/chat/data/models/chat_model.dart'; // Seu ChatMessage
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class ChatHistoryService {
  // Obtém token JWT para autorização nas requisições
  static Future<String?> _getAccessToken() async {
    final token = await TokenService.getToken();
    if (token == null) {
      debugPrint("[ChatHistoryService] Token não encontrado, usuário não autenticado!");
    }
    return token;
  }

  /// Busca o histórico de mensagens para uma viagem específica.
  static Future<List<ChatMessage>> fetchHistory(int travelId) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/get_chat_history/$travelId/');
    debugPrint("[ChatHistoryService] GET histórico de chat em $url");

    final token = await _getAccessToken();
    if (token == null) {
      throw Exception("Token JWT não encontrado. Usuário não autenticado.");
    }

    final response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode != 200) {
      debugPrint("[ChatHistoryService] Falha ao buscar histórico: ${response.statusCode} ${response.body}");
      throw Exception("Erro ao buscar histórico de chat: ${response.statusCode}");
    }

    final dynamic decoded = jsonDecode(response.body);
    List<dynamic> data;

    if (decoded is List) {
      data = decoded;
    } else if (decoded is Map<String, dynamic> &&
        decoded.containsKey('chat_history') &&
        decoded['chat_history'] is List) {
      data = decoded['chat_history'] as List<dynamic>;
    } else {
      debugPrint('[ChatHistoryService] Formato JSON inesperado ou chave "chat_history" ausente: $decoded');
      return [];
    }

    // Obter e-mail do usuário atual para diferenciar mensagens
    final _secureStorage = FlutterSecureStorage();  // Usar Flutter Secure Storage
    final currentEmail = await _secureStorage.read(key: 'user_email');
    if (currentEmail == null || currentEmail.isEmpty) {
      debugPrint("[ChatHistoryService] AVISO: user_email não encontrado em FlutterSecureStorage.");
    }

    debugPrint("[ChatHistoryService] Histórico recebido: ${data.length} mensagens.");

    List<ChatMessage> messages = [];
    for (var item in data) {
      if (item is! Map<String, dynamic>) {
        debugPrint("[ChatHistoryService] Item do histórico não é Map<String, dynamic>: $item. Ignorando.");
        continue;
      }
      final sender = item['user'] as String? ?? '';

      // Parse do timestamp com fallback
      DateTime messageTimestamp;
      final timestampString = item['timestamp'] as String?;
      if (timestampString != null && timestampString.isNotEmpty) {
        try {
          messageTimestamp = DateTime.parse(timestampString);
        } catch (e) {
          debugPrint("[ChatHistoryService] Erro parseando timestamp '$timestampString': $e. Usando Epoch.");
          messageTimestamp = DateTime.fromMillisecondsSinceEpoch(0);
        }
      } else {
        debugPrint("[ChatHistoryService] Timestamp nulo ou vazio na mensagem: $item. Usando Epoch.");
        messageTimestamp = DateTime.fromMillisecondsSinceEpoch(0);
      }

      messages.add(ChatMessage(
        text: item['message'] as String? ?? '',
        isDriver: sender.isNotEmpty && sender.toLowerCase() == currentEmail?.toLowerCase(),
        senderId: sender,
        timestamp: messageTimestamp,
      ));
    }

    debugPrint("[ChatHistoryService] Histórico convertido para ${messages.length} mensagens.");
    return messages;
  }
}
