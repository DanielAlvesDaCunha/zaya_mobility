import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http; // Importando o http
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/universalServices/TokenService.dart';
import 'package:syt/utils/base_url.dart';

class LoginService {
  /// Faz o login do usuário e salva os tokens
  static Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${UrlGlobal.baseUrl}/accounts/token/');
    try {
      debugPrint('➡️ Iniciando login para: $email');
      debugPrint('➡️ URL de login: $uri');
      debugPrint('➡️ Corpo da requisição: ${json.encode({'email': email, 'password': password})}');

      final login = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': email, 'password': password}),
      );

      debugPrint('⬅️ Recebido status: ${login.statusCode}');
      debugPrint('⬅️ Body da resposta: ${login.body}');

      if (login.statusCode == 200) {
        final data = json.decode(login.body);
        final accessToken = data['access'];
        final refreshToken = data['refresh'];
        debugPrint('✔️ Tokens recebidos:\n • access: $accessToken\n • refresh: $refreshToken');
        await TokenService.saveTokens(accessToken, refreshToken);
        debugPrint('💾 Tokens salvos com sucesso.');
        return {'success': true, 'data': data};

      } else if (login.statusCode == 401) {
        final errorBody = json.decode(login.body);
        final detail = (errorBody['detail'] ?? '').toString();

        if (detail.contains('active session')) {
          debugPrint('⚠️ Usuário já tem sessão ativa.');
          return {
            'success': false,
            'message': 'Usuário já tem uma sessão ativa.',
          };
        } else if (detail.contains('Invalid email or password')) {
          debugPrint('⚠️ Credenciais inválidas.');
          return {
            'success': false,
            'message': 'Credenciais inválidas. Verifique o e-mail e a senha.',
          };
        } else {
          debugPrint('⚠️ Erro 401 genérico: $detail');
          return {
            'success': false,
            'message': detail,
          };
        }

      } else if (login.statusCode == 400) {
        final errorBody = json.decode(login.body);
        final detail = (errorBody['detail'] ?? 'Erro de validação no login.').toString();
        debugPrint('⚠️ Erro de validação (400): $detail');
        return {
          'success': false,
          'message': detail,
        };

      } else {
        debugPrint('❌ Erro desconhecido (status ${login.statusCode}).');
        return {'success': false, 'message': 'Erro desconhecido no login.'};
      }
    } catch (e) {
      debugPrint('🚨 Exceção ao tentar fazer login: $e');
      return {'success': false, 'message': 'Erro de conexão: $e'};
    }
  }
}
