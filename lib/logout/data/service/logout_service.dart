import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // Usando Flutter Secure Storage
import 'package:syt/utils/base_url.dart';

class LogoutService {
  /// Faz logout do usuário: envia refresh token e access token, limpa local
  static Future<Map<String, dynamic>> logout() async {
    try {
      final _secureStorage = FlutterSecureStorage();
      final refreshToken = await _secureStorage.read(key: 'refresh_token');
      final accessToken = await _secureStorage.read(key: 'access_token');

      if (refreshToken == null) {
        return {
          'success': false,
          'message': 'Refresh token não encontrado. Faça login novamente.'
        };
      }

      final headers = {
        'Content-Type': 'application/json',
        if (accessToken != null) 'Authorization': 'Bearer $accessToken',
      };
      final body = jsonEncode({'refresh': refreshToken});

      final response = await http.post(
        Uri.parse('${UrlGlobal.baseUrl}/accounts/logout/'),
        headers: headers,
        body: body,
      );

      print('Logout API: ${response.statusCode} - ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        // Limpa tokens armazenados no Flutter Secure Storage
        await _secureStorage.delete(key: 'access_token');
        await _secureStorage.delete(key: 'refresh_token');

        return {'success': true, 'message': 'Logout realizado com sucesso.'};
      } else {
        final errorBody = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorBody['detail'] ?? 'Falha ao fazer logout.'
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Erro de conexão ao fazer logout: $e'
      };
    }
  }
}
