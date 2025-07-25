import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/token_service.dart'; // <-- IMPORTANTE
import 'package:syt/utils/base_url.dart';

class LogoutService {
  /// Faz logout do usuário: garante um token de acesso válido, envia para a API, e limpa localmente.
  static Future<Map<String, dynamic>> logout() async {
    try {
      final _secureStorage = FlutterSecureStorage();
      final refreshToken = await _secureStorage.read(key: 'refresh_token');

      if (refreshToken == null) {
        // Se não há token, não há sessão para encerrar no servidor.
        return {'success': true, 'message': 'Nenhuma sessão local para encerrar.'};
      }

      // ✅ CORREÇÃO DEFINITIVA: Pega um token de acesso VÁLIDO antes de fazer a chamada.
      // O TokenService vai renová-lo se estiver expirado.
      final accessToken = await TokenService.getToken();

      // Se mesmo após a tentativa de renovação não conseguirmos um token,
      // prosseguimos com o logout local.
      if (accessToken == null) {
        return {
          'success': false,
          'message': 'Não foi possível obter um token de acesso válido, mas o logout local será feito.'
        };
      }

      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken', // <-- Usamos o token fresco aqui
      };
      final body = jsonEncode({'refresh': refreshToken});

      final response = await http.post(
        Uri.parse('${UrlGlobal.baseUrl}/accounts/logout/'),
        headers: headers,
        body: body,
      );

      print('Logout API: ${response.statusCode} - ${response.body}');

      // Se o logout no servidor foi bem-sucedido (ou se o token já era inválido),
      // consideramos a operação um sucesso.
      if (response.statusCode == 200 || response.statusCode == 204 || response.statusCode == 401) {
        return {'success': true, 'message': 'Sessão finalizada no servidor.'};
      } else {
        final errorBody = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorBody['detail'] ?? 'Falha ao fazer logout no servidor.'
        };
      }
    } catch (e) {
      // Em caso de erro de conexão, ainda permitimos que o logout local prossiga.
      return {
        'success': false,
        'message': 'Erro de conexão ao fazer logout: $e'
      };
    }
  }
}
