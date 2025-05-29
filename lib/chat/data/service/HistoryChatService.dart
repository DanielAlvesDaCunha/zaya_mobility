import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:syt/chat/data/models/ChatModel.dart';
import 'package:syt/universalServices/TokenService.dart';
import 'package:syt/utils/base_url.dart';

class ChatHistoryService {
  /// Recupera o token de acesso atual do usuário
  static Future<String?> _getAccessToken() async {
    final token = await TokenService.getToken();
    if (token == null) {
      debugPrint("Token não encontrado, usuário não autenticado!");
    }
    return token;
  }

  /// Busca o histórico de mensagens de um travelId
  static Future<List<ChatMessage>> fetchHistory(int travelId) async {
    final url = Uri.parse(
      '${UrlGlobal.baseUrl}/travels/get_chat_history/$travelId/',
    );
    debugPrint("GET histórico de chat em $url");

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
      debugPrint(
        "Falha ao buscar histórico: ${response.statusCode} ${response.body}",
      );
      throw Exception(
        "Erro ao buscar histórico de chat: ${response.statusCode}",
      );
    }

    // Decodifica o JSON genérico
    final dynamic decoded = jsonDecode(response.body);

    // Extrai corretamente a lista vindo em "chat_history"
    List<dynamic> data;
    if (decoded is List) {
      data = decoded;
    } else if (decoded is Map<String, dynamic> &&
        decoded['chat_history'] is List) {
      data = decoded['chat_history'] as List<dynamic>;
    } else {
      throw Exception('Formato de JSON inesperado: $decoded');
    }

    // Pega o e-mail do usuário logado
    final prefs = await SharedPreferences.getInstance();
    final currentEmail = prefs.getString('user_email') ?? '';

    debugPrint("Histórico recebido: ${data.length} mensagens.");

    // Mapeia para ChatMessage
    return data.map((item) {
      final msg = item as Map<String, dynamic>;
      final sender = msg['user'] as String? ?? '';

      return ChatMessage(
        text: msg['message']     as String? ?? '',
        // agora usamos o email para decidir:
        isDriver: sender == currentEmail,
        timestamp: msg['timestamp'] != null
            ? DateTime.parse(msg['timestamp'] as String)
            : null,
      );
    }).toList();
  }
}
