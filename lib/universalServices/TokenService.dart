import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // Armazenamento seguro
import 'package:syt/main.dart';
import 'package:syt/utils/base_url.dart';

class TokenService {
  static final Dio dio = Dio();
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static Future<String?>? _refreshFuture;

  /// Recupera o e-mail guardado (ou null se não houver)
  static Future<String?> getLoggedInUserEmail() async {
    final email = await _secureStorage.read(key: 'user_email');
    debugPrint('[TokenService] getLoggedInUserEmail: $email');
    return email;
  }

  /// Retorna o access token armazenado (se ainda válido em termos de expiração),
  /// ou tenta renová‐lo via refresh. Se não conseguir, retorna null.
  static Future<String?> getToken() async {
    // Se já há um refresh em andamento, aguarda e retorna o token resultante
    if (_refreshFuture != null) {
      await _refreshFuture;
      return _secureStorage.read(key: 'access_token');
    }

    String? accessToken = await _secureStorage.read(key: 'access_token');
    debugPrint('[TokenService] getToken: access armazenado => \$accessToken');

    if (accessToken == null || await _isTokenNearExpiry(accessToken)) {
      debugPrint(
          '[TokenService] getToken: token nulo ou perto de expirar. Iniciando refresh...');
      _refreshFuture = (() async {
        final newToken = await refreshAccessToken();
        return newToken;
      })()
          .whenComplete(() => _refreshFuture = null);

      accessToken = await _refreshFuture;
      if (accessToken == null) {
        debugPrint(
            '[TokenService] getToken: Falha ao renovar token. Nenhum disponível.');
      } else {
        debugPrint('[TokenService] getToken: Novo access obtido via refresh.');
      }
    } else {
      debugPrint('[TokenService] getToken: access salvo ainda válido.');
    }
    return accessToken;
  }

  /// Verifica se o token está perto de expirar (menos de 2 minutos).
   static bool _isTokenNearExpiry(String token) {
    final payload = _decodePayload(token);
    if (payload == null || payload['exp'] == null) return true;
    final expiry =
        DateTime.fromMillisecondsSinceEpoch((payload['exp'] as int) * 1000);
    return DateTime.now().isAfter(expiry.subtract(const Duration(minutes: 2)));
  }
  static Map<String, dynamic>? _decodePayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(payload));
      return jsonDecode(decoded) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Refresh do access + refresh token
  static Future<String?> refreshAccessToken() async {
    final storedRefresh = await _secureStorage.read(key: 'refresh_token');
    if (storedRefresh == null) return null;

    try {
      final response = await dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/',
        data: {'refresh': storedRefresh},
        options: Options(headers: {'Content-Type': 'application/json'}),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        final newAccess = data['access'] as String?;
        final newRefresh = data['refresh'] as String?;
        if (newAccess == null) return null;

        await saveTokens(newAccess, newRefresh ?? storedRefresh);
        return newAccess;
      }

      if (response.statusCode == 401) {
        await clearTokens();
        redirectToLogin();
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await clearTokens();
        redirectToLogin();
      }
      return null;
    }
  }

  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    await _secureStorage.write(key: 'access_token', value: accessToken);
    await _secureStorage.write(key: 'refresh_token', value: refreshToken);
    debugPrint('[TokenService] saveTokens: Tokens gravados com sucesso.');
    debugPrint(
        '[TokenService] saveTokens: access_token = $accessToken, refresh_token = $refreshToken');
  }

  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    await _secureStorage.delete(key: 'user_email');
    debugPrint('[TokenService] clearTokens: dados removidos.');
  }

  static void redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState
          ?.pushNamedAndRemoveUntil('/login', (r) => false);
    });
  }
  
  static Future<String?> getStoredTokenWithoutRefresh() async {
    final accessToken = await _secureStorage.read(key: 'access_token');
    if (accessToken == null || _isTokenNearExpiry(accessToken)) {
      debugPrint('[TokenService] Token ausente ou perto de expirar');
      return null;
    }
    debugPrint('[TokenService] Token válido encontrado');
    return accessToken;
  }
}
