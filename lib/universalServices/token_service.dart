import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syt/main.dart'; // Verifique se este import está correto para o navigatorKey
import 'package:syt/utils/base_url.dart'; // Verifique se este import está correto para a sua URL

class TokenService {
  static final Dio _dio = Dio();
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  // "Lock" para evitar múltiplas renovações de token ao mesmo tempo.
  static Future<String?>? _refreshFuture;

  /// Retorna o access token. Se estiver expirado, tenta renová-lo.
  /// Lida com chamadas concorrentes de forma segura.
  static Future<String?> getToken() async {
    if (_refreshFuture != null) {
      debugPrint('[TokenService] Renovação já em andamento, aguardando...');
      return _refreshFuture;
    }

    String? accessToken = await _secureStorage.read(key: 'access_token');

    if (accessToken == null || _isTokenNearExpiry(accessToken)) {
      debugPrint(
          '[TokenService] Token nulo ou perto de expirar. Iniciando renovação...');

      _refreshFuture = refreshAccessToken();

      _refreshFuture!.whenComplete(() {
        _refreshFuture = null;
      });

      return _refreshFuture;
    }

    debugPrint('[TokenService] Token do storage ainda é válido.');
    return accessToken;
  }

  /// Salva os tokens no armazenamento seguro.
  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    await _secureStorage.write(key: 'access_token', value: accessToken);
    await _secureStorage.write(key: 'refresh_token', value: refreshToken);
    debugPrint('[TokenService] Tokens salvos com sucesso.');
  }

  /// Limpa todos os tokens (usado para logout).
  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    await _secureStorage.delete(key: 'user_email');
    debugPrint('[TokenService] Todos os tokens foram limpos.');
  }

  /// Renova o access token usando o refresh token.
  static Future<String?> refreshAccessToken() async {
    final refreshToken = await _secureStorage.read(key: 'refresh_token');
    if (refreshToken == null) {
      debugPrint(
          '[TokenService] FALHA: Refresh token não encontrado. Redirecionando para login.');
      await clearTokens();
      redirectToLogin();
      return null;
    }

    try {
      debugPrint('[TokenService] Tentando renovar com o refresh token...');
      final response = await _dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/',
        data: {'refresh': refreshToken},
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newAccessToken = data['access'] as String;

        // ✅ LÓGICA CORRETA E SEGURA APLICADA
        final newRefreshToken = data['refresh'] as String?;

        // Se o servidor não retornou um novo refresh token, isso é uma falha crítica.
        // O token antigo agora está na blacklist. A ação mais segura é deslogar.
        if (newRefreshToken == null) {
          debugPrint(
              '[TokenService] FALHA CRÍTICA: A renovação foi bem-sucedida, mas nenhum novo refresh token foi fornecido. O token antigo agora está na blacklist. Deslogando por segurança.');
          await clearTokens();
          redirectToLogin();
          return null; // Interrompe o fluxo
        }

        // Somente se recebermos um novo refresh token, salvamos ambos.
        await saveTokens(newAccessToken, newRefreshToken);
        debugPrint(
            '[TokenService] Token renovado com sucesso, incluindo um novo refresh token.');
        return newAccessToken;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        debugPrint(
            '[TokenService] FALHA: Refresh token inválido (401). Provavelmente blacklisted. Deslogando.');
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
  static Map<String, dynamic>? _decodePayload(String token) {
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
    final payload = _decodePayload(token);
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

  /// Obtém o email do usuário logado.
  static Future<String?> getLoggedInUserEmail() async {
    final email = await _secureStorage.read(key: 'user_email');
    debugPrint('[TokenService] getLoggedInUserEmail: $email');
    return email;
  }
}
