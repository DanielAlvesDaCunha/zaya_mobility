import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/utils/base_url.dart';

class LogoutService {
  /// Faz logout do usuário: envia refresh token e access token, limpa local
  static Future<Map<String, dynamic>> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      final accessToken = prefs.getString('access_token');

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
        // Limpa tokens armazenados
        await prefs.remove('access_token');
        await prefs.remove('refresh_token');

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
