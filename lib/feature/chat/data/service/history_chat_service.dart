import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syt/feature/chat/data/models/chat_model.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class ChatHistoryService {
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  // O método _getAccessToken() foi removido.

  /// Busca o histórico de mensagens para uma viagem específica.
  static Future<List<ChatMessage>> fetchHistory(int travelId) async {
    final url = '${UrlGlobal.baseUrl}/travels/get_chat_history/$travelId/';
    debugPrint("[ChatHistoryService] GET histórico de chat em $url");

    try {
      // 2. A chamada agora usa Dio. O interceptor cuidará do token.
      final response = await _dio.get(url);

      if (response.statusCode != 200) {
        debugPrint(
            "[ChatHistoryService] Falha ao buscar histórico: ${response.statusCode} ${response.data}");
        throw Exception(
            "Erro ao buscar histórico de chat: ${response.statusCode}");
      }

      // 3. Dio já decodifica o JSON, então usamos response.data diretamente.
      final dynamic decoded = response.data;
      List<dynamic> data;

      if (decoded is List) {
        data = decoded;
      } else if (decoded is Map<String, dynamic> &&
          decoded.containsKey('chat_history') &&
          decoded['chat_history'] is List) {
        data = decoded['chat_history'] as List<dynamic>;
      } else {
        debugPrint(
            '[ChatHistoryService] Formato JSON inesperado ou chave "chat_history" ausente: $decoded');
        return [];
      }

      // O resto da lógica de parsing permanece o mesmo.
      final _secureStorage = FlutterSecureStorage();
      final currentEmail = await _secureStorage.read(key: 'user_email');
      if (currentEmail == null || currentEmail.isEmpty) {
        debugPrint(
            "[ChatHistoryService] AVISO: user_email não encontrado em FlutterSecureStorage.");
      }

      debugPrint(
          "[ChatHistoryService] Histórico recebido: ${data.length} mensagens.");

      List<ChatMessage> messages = [];
      for (var item in data) {
        if (item is! Map<String, dynamic>) {
          debugPrint(
              "[ChatHistoryService] Item do histórico não é Map<String, dynamic>: $item. Ignorando.");
          continue;
        }
        final sender = item['user'] as String? ?? '';
        
        DateTime messageTimestamp;
        final timestampString = item['timestamp'] as String?;
        if (timestampString != null && timestampString.isNotEmpty) {
          try {
            messageTimestamp = DateTime.parse(timestampString);
          } catch (e) {
            debugPrint(
                "[ChatHistoryService] Erro parseando timestamp '$timestampString': $e. Usando Epoch.");
            messageTimestamp = DateTime.fromMillisecondsSinceEpoch(0);
          }
        } else {
          debugPrint(
              "[ChatHistoryService] Timestamp nulo ou vazio na mensagem: $item. Usando Epoch.");
          messageTimestamp = DateTime.fromMillisecondsSinceEpoch(0);
        }

        messages.add(ChatMessage(
          text: item['message'] as String? ?? '',
          isDriver: sender.isNotEmpty &&
              sender.toLowerCase() == currentEmail?.toLowerCase(),
          senderId: sender,
          timestamp: messageTimestamp,
        ));
      }

      debugPrint(
          "[ChatHistoryService] Histórico convertido para ${messages.length} mensagens.");
      return messages;
    } on DioException catch (e) {
      debugPrint("[ChatHistoryService] DioException: ${e.response?.data ?? e.message}");
      throw Exception("Erro ao buscar histórico de chat: ${e.message}");
    }
  }
}
