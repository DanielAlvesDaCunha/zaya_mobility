import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class LogoutService {
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  /// Faz logout do usuário, invalidando o refresh token na API.
  static Future<Map<String, dynamic>> logout() async {
    try {
      final _secureStorage = FlutterSecureStorage();
      final refreshToken = await _secureStorage.read(key: 'refresh_token');

      if (refreshToken == null) {
        return {'success': true, 'message': 'Nenhuma sessão local para encerrar.'};
      }

      // 2. A lógica de obter token e adicionar headers foi removida.
      final body = {'refresh': refreshToken};

      // 3. A chamada agora usa Dio. O interceptor cuidará do token de acesso.
      final response = await _dio.post(
        '${UrlGlobal.baseUrl}/accounts/logout/',
        data: body,
      );

      debugPrint('Logout API: ${response.statusCode} - ${response.data}');

      // Se o logout foi bem-sucedido (200, 204), consideramos a operação um sucesso.
      if (response.statusCode == 200 || response.statusCode == 204) {
        return {'success': true, 'message': 'Sessão finalizada no servidor.'};
      } else {
        final errorBody = response.data;
        return {
          'success': false,
          'message': errorBody?['detail'] ?? 'Falha ao fazer logout no servidor.'
        };
      }
    } on DioException catch (e) {
      // 4. Tratamento de erro específico para Dio.
      // Se a API retornar 401, significa que o refresh token já era inválido,
      // o que para o logout é um resultado funcionalmente bem-sucedido.
      if (e.response?.statusCode == 401) {
        return {'success': true, 'message': 'Sessão já estava inválida no servidor.'};
      }
      // Para outros erros (ex: sem conexão), a limpeza local ainda ocorrerá.
      return {
        'success': false,
        'message': 'Erro de conexão ao fazer logout: ${e.response?.data ?? e.message}'
      };
    }
  }
}
