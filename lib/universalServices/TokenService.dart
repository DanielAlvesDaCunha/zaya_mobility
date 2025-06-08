import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // ← substituído
import 'package:syt/main.dart';
import 'package:syt/utils/base_url.dart';           // Para navigatorKey

class TokenService {
  static final Dio dio = Dio();
  static Timer? _refreshTimer;            // ← mantido
  static const _secureStorage = FlutterSecureStorage(); // ← adicionada

  /// Obtém o access token salvo no secure storage e verifica sua validade.
  static Future<String?> getToken() async {
    String? accessToken = await _secureStorage.read(key: 'access_token');
    debugPrint('[TokenService] getToken: access token inicial: $accessToken');

    if (accessToken == null || await isTokenExpired(accessToken)) {
      debugPrint('[TokenService] getToken: token nulo/expirado → refresh...');
      accessToken = await refreshAccessToken();
    }

    if (accessToken != null) {
      // agenda futuros refreshes automáticos de acordo com o exp
      _scheduleAutoRefresh(accessToken); // ← mantido
    }

    return accessToken;
  }

  /// Redireciona para a tela de login.
  static void redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[TokenService] Redirecionando para a tela de login...');
      navigatorKey.currentState
          ?.pushNamedAndRemoveUntil('/login', (Route<dynamic> route) => false);
    });
  }

  /// Decodifica o payload de um token JWT.
  static Map<String, dynamic>? _decodePayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      return payload as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[TokenService] _decodePayload: Erro ao decodificar payload: $e');
      return null;
    }
  }

  /// Verifica se o token está expirado ou perto de expirar (2 minutos).
  static Future<bool> isTokenExpired(String token) async {
    final payload = _decodePayload(token);
    if (payload == null || payload['exp'] == null) return true;
    final expiry = DateTime.fromMillisecondsSinceEpoch((payload['exp'] as int) * 1000);
    return DateTime.now().isAfter(expiry.subtract(const Duration(minutes: 2)));
  }

  /// Atualiza o access token usando o refresh token.
  static Future<String?> refreshAccessToken() async {
    final refreshToken = await _secureStorage.read(key: 'refresh_token');
    if (refreshToken == null) return null;

    debugPrint('[TokenService] refreshAccessToken: tentando renovar...');
    try {
      final response = await dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/',
        data: {'refresh': refreshToken},
        options: Options(headers: {'Content-Type': 'application/json'}),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newAccessToken = data['access'] as String;
        final newRefreshToken = data['refresh'] as String? ?? refreshToken;

        await saveTokens(newAccessToken, newRefreshToken);
        debugPrint('[TokenService] refreshAccessToken: renovado com sucesso');
        return newAccessToken;
      } else if (response.statusCode == 401) {
        // refresh token inválido
        await clearTokens();  // cancela timer
        redirectToLogin();
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await clearTokens();
        redirectToLogin();
      }
    }
    return null;
  }

  /// Salva os tokens no secure storage.
  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    await _secureStorage.write(key: 'access_token', value: accessToken);
    await _secureStorage.write(key: 'refresh_token', value: refreshToken);
    debugPrint('[TokenService] saveTokens: gravado no secure storage');

    // agenda futuros refreshes
    _scheduleAutoRefresh(accessToken);
  }

  /// Limpa tokens do secure storage.
  static Future<void> clearTokens() async {
    _refreshTimer?.cancel();
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    await _secureStorage.delete(key: 'user_email');
    debugPrint('[TokenService] clearTokens: secure storage limpo');
  }

  /// Obtém o email do usuário logado.
  static Future<String?> getLoggedInUserEmail() async {
    String? email = await _secureStorage.read(key: 'user_email');
    debugPrint('[TokenService] getLoggedInUserEmail: $email');

    if (email == null || email.isEmpty) {
      final token = await getToken();
      final payload = token != null ? _decodePayload(token) : null;
      email = payload?['email'] as String? ?? payload?['user_email'] as String?;
      if (email != null) {
        await _secureStorage.write(key: 'user_email', value: email);
        debugPrint('[TokenService] getLoggedInUserEmail: salvo no secure storage');
      }
    }
    return (email?.isEmpty ?? true) ? null : email;
  }

  /// Agenda o primeiro refresh em 5 minutos.
  static void scheduleInitialRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(minutes: 5), () async {
      debugPrint('[TokenService] scheduleInitialRefresh: disparando...');
      final newToken = await refreshAccessToken();
      if (newToken != null) _scheduleAutoRefresh(newToken);
    });
  }

  /// Faz requisição autenticada, forçando retry em 401.
  static Future<Response?> authorizedRequest(
    String url, {
    String method = 'GET',
    Map<String, dynamic>? data,
    Options? options,
  }) async {
    final token = await getToken();
    if (token == null) {
      redirectToLogin();
      return null;
    }

    final requestOptions = (options ?? Options()).copyWith(
      method: method,
      headers: {
        ...?options?.headers,
        'Authorization': 'Bearer $token',
        if (options?.contentType == null && data is Map)
          'Content-Type': 'application/json',
      },
    );

    try {
      return await dio.request(url, data: data, options: requestOptions);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _secureStorage.delete(key: 'access_token');
        final newT = await refreshAccessToken();
        if (newT != null) {
          requestOptions.headers!['Authorization'] = 'Bearer $newT';
          return await dio.request(url, data: data, options: requestOptions);
        } else {
          redirectToLogin();
        }
      }
      return e.response;
    }
  }

  /// Agenda futuros refreshes 2 min antes de expirar.
  static void _scheduleAutoRefresh(String token) {
    _refreshTimer?.cancel();
    final payload = _decodePayload(token);
    if (payload == null || payload['exp'] == null) return;

    final expiry = DateTime.fromMillisecondsSinceEpoch((payload['exp'] as int) * 1000);
    final refreshAt = expiry.subtract(const Duration(minutes: 2));
    final delay = refreshAt.difference(DateTime.now()).isNegative
        ? Duration.zero
        : refreshAt.difference(DateTime.now());

    _refreshTimer = Timer(delay, () {
      debugPrint('[TokenService] _scheduleAutoRefresh: disparando automático');
      refreshAccessToken();
    });

    debugPrint('[TokenService] próximo refresh em $refreshAt');
  }
}
