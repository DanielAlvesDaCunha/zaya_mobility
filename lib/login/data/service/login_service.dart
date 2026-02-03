import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:syt/drawer/data/service/account_service.dart';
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
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': email, 'password': password}),
      );

      debugPrint('⬅️ Recebido status: ${response.statusCode}');
      debugPrint('⬅️ Body da resposta: ${response.body}');

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final accessToken = data['access'] as String?;
        final refreshToken = data['refresh'] as String?;

        if (accessToken == null || refreshToken == null) {
          return {'success': false, 'message': 'Tokens incompletos.'};
        }

        // 1) Salva os tokens
        await TokenService.saveTokens(accessToken, refreshToken);
        debugPrint('💾 Tokens salvos com sucesso.');

        // 2) ✅ CORREÇÃO MELHORADA ✅
        // Busca as informações completas do usuário na API e as salva localmente.
        // Isso garante que o nome, e-mail, etc., estarão disponíveis em todo o app.
        debugPrint('[LoginService] Buscando informações do usuário...');
        final userInfo = await AccountService.getUserInfo();
        if (userInfo == null || userInfo['name'] == null) {
          debugPrint('[LoginService] ERRO: Falha ao buscar informações do usuário após o login.');
          debugPrint('[LoginService] Limpando tokens e abortando login...');
          await TokenService.clearTokens();
          return {
            'success': false,
            'message': 'Erro ao carregar informações do usuário. Por favor, tente novamente.'
          };
        } else {
          debugPrint('[LoginService] ✅ Informações do usuário (nome: ${userInfo['name']}) salvas com sucesso após o login.');
        }

        return {'success': true, 'data': data};
      } else if (response.statusCode == 401) {
        // ... (o restante do tratamento de erro permanece o mesmo)
        final errorBody = json.decode(response.body) as Map<String, dynamic>;
        final detail = (errorBody['detail'] ?? '').toString();

        if (detail.contains('active session')) {
          return {'success': false, 'message': 'Usuário já tem uma sessão ativa.'};
        } else if (detail.contains('Invalid email or password')) {
          return {'success': false, 'message': 'Credenciais inválidas. Verifique o e-mail e a senha.'};
        } else {
          return {'success': false, 'message': detail};
        }
      } else {
        return {'success': false, 'message': 'Erro desconhecido no login.'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Erro de conexão: $e'};
    }
  }
}