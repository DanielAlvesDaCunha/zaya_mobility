import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class LoginService {
  /// Faz o login do usuário e salva os tokens utilizando http
  static Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${UrlGlobal.baseUrl}/accounts/token/');
    try {
      debugPrint('➡️ Iniciando login para: $email');
      debugPrint('➡️ URL de login: $uri');
      debugPrint('➡️ Corpo da requisição: ${json.encode({'email': email, 'password': password})}');

      // Usando http para fazer a requisição
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
        },
        body: json.encode({'email': email, 'password': password}),
      );

      debugPrint('⬅️ Recebido status: ${response.statusCode}');
      debugPrint('⬅️ Body da resposta: ${response.body}');

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final accessToken = data['access'] as String?;
        final refreshToken = data['refresh'] as String?;

        if (accessToken == null || refreshToken == null) {
          debugPrint('[LoginService] login: payload incompleto.');
          return {
            'success': false,
            'message': 'Tokens incompletos.',
          };
        }

        // 1) Salva os tokens de forma segura
        await TokenService.saveTokens(accessToken, refreshToken);

        debugPrint('💾 Tokens salvos com sucesso.');

        return {'success': true, 'data': data};
      } else if (response.statusCode == 401) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>;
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
      } else if (response.statusCode == 400) {
        final errorBody = json.decode(response.body) as Map<String, dynamic>;
        final detail = (errorBody['detail'] ?? 'Erro de validação no login.').toString();
        debugPrint('⚠️ Erro de validação (400): $detail');
        return {
          'success': false,
          'message': detail,
        };
      } else {
        debugPrint('❌ Erro desconhecido (status ${response.statusCode}).');
        return {'success': false, 'message': 'Erro desconhecido no login.'};
      }
    } catch (e) {
      debugPrint('🚨 Exceção ao tentar fazer login: $e');
      return {'success': false, 'message': 'Erro de conexão: $e'};
    }
  }
}
