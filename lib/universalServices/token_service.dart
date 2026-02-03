import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syt/main.dart'; // Verifique se este import está correto para o navigatorKey
import 'package:syt/utils/base_url.dart'; // Verifique se este import está correto para a sua URL

/// Gerencia o armazenamento e a renovação de tokens de autenticação.
class TokenService {
  static final Dio _dio = Dio();
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  // "Lock" para evitar múltiplas renovações de token ao mesmo tempo.
  static Future<String?>? _refreshFuture;

  /// Apenas lê o access token do armazenamento. Usado pelo AuthInterceptor.
  static Future<String?> getStoredAccessToken() async {
    return await _secureStorage.read(key: 'access_token');
  }

  /// Obtém um token de acesso VÁLIDO, renovando-o se estiver perto de expirar.
  /// Ideal para conexões de longa duração (WebSockets) que precisam de um token
  /// válido no momento da conexão.
  static Future<String?> getFreshAccessToken() async {
    String? accessToken = await _secureStorage.read(key: 'access_token');

    if (accessToken != null && !_isTokenNearExpiry(accessToken)) {
      if (_refreshFuture != null) {
        // Se outra chamada já está renovando, apenas aguarda o resultado dela.
        debugPrint('[TokenService] Renovação em andamento, aguardando...');
        return _refreshFuture;
      }
      // Se não, o token atual é válido.
      return accessToken;
    }

    // Se o token está expirado ou nulo, inicia a renovação (se já não estiver em andamento).
    _refreshFuture ??= refreshAccessToken();
    final newAccessToken = await _refreshFuture;
    _refreshFuture = null; // Limpa para permitir futuras renovações.

    return newAccessToken;
  }

  /// Salva ambos os tokens no armazenamento seguro.
  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    await _secureStorage.write(key: 'access_token', value: accessToken);
    await _secureStorage.write(key: 'refresh_token', value: refreshToken);
    debugPrint('[TokenService] Tokens salvos com sucesso.');
  }

  /// Limpa todos os dados de sessão do armazenamento seguro (usado para logout).
  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    await _secureStorage.delete(key: 'user_email');
    await _secureStorage.delete(key: 'user_name');
    debugPrint(
        '[TokenService] Todos os tokens e dados de sessão foram limpos.');
  }

  /// Renova o access token usando o refresh token.
  static Future<String?> refreshAccessToken() async {
    final refreshToken = await _secureStorage.read(key: 'refresh_token');
    if (refreshToken == null) {
      debugPrint('[TokenService] FALHA: Refresh token não encontrado. Deslogando.');
      await clearTokens();
      redirectToLogin();
      return null;
    }

    try {
      debugPrint('[TokenService] Tentando renovar o token de acesso...');
      final response = await _dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/',
        data: {'refresh': refreshToken},
      );

      if (response.statusCode == 200) {
        final newAccessToken = response.data['access'] as String;
        final newRefreshToken = response.data['refresh'] as String?;

        if (newRefreshToken == null) {
          debugPrint('[TokenService] FALHA CRÍTICA: Nenhum novo refresh token foi recebido. Deslogando por segurança.');
          await clearTokens();
          redirectToLogin();
          return null;
        }

        await saveTokens(newAccessToken, newRefreshToken);
        debugPrint('[TokenService] Token renovado com sucesso.');
        return newAccessToken;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        debugPrint('[TokenService] FALHA: Refresh token inválido (401). Deslogando.');
        await clearTokens();
        redirectToLogin();
      } else {
        debugPrint('[TokenService] ERRO Dio ao renovar: ${e.message}');
      }
    } catch (e) {
      debugPrint('[TokenService] ERRO inesperado ao renovar: $e');
    }
    return null;
  }
  
  /// Decodifica o payload do token JWT.
  static Map<String, dynamic>? decodePayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload =
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      return jsonDecode(payload);
    } catch (e) {
      return null;
    }
  }

  /// Verifica se o token expira nos próximos 2 minutos.
  static bool _isTokenNearExpiry(String token) {
    final payload = decodePayload(token);
    if (payload == null || payload['exp'] == null) return true;
    final expiry =
        DateTime.fromMillisecondsSinceEpoch((payload['exp'] as int) * 1000);
    return DateTime.now().isAfter(expiry.subtract(const Duration(minutes: 2)));
  }


  /// Redireciona o usuário para a tela de login.
  static void redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[TokenService] Redirecionando para a tela de login...');
      navigatorKey.currentState
          ?.pushNamedAndRemoveUntil('/login', (route) => false);
    });
  }

  /// Salva o nome do usuário no armazenamento seguro.
  static Future<void> saveUserName(String name) async {
    await _secureStorage.write(key: 'user_name', value: name);
    debugPrint('[TokenService] Nome do usuário ($name) salvo com sucesso.');
  }

  /// Salva o email do usuário no armazenamento seguro.
  static Future<void> saveUserEmail(String email) async {
    await _secureStorage.write(key: 'user_email', value: email);
  }

  /// Obtém o email do usuário logado.
  static Future<String?> getLoggedInUserEmail() async {
    return await _secureStorage.read(key: 'user_email');
  }

  /// Obtém o nome do usuário logado.
  static Future<String?> getUserName() async {
    return await _secureStorage.read(key: 'user_name');
  }
}
