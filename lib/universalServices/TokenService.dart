import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/main.dart';
import 'package:syt/utils/base_url.dart';

class TokenService {
  static final Dio dio = Dio();

  /// Obtém o access token salvo no SharedPreferences e verifica sua validade
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    String? accessToken = prefs.getString('access_token');

    if (accessToken == null || await isTokenExpired(accessToken)) {
      accessToken = await refreshAccessToken();
    }
    debugPrint('[TokenService] access token (armazenado): $accessToken');

    return accessToken;
  }

  /// Redireciona para a tela de login
  static void redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState
          ?.pushReplacementNamed('/login');
    });
  }

  /// Verifica se o token está expirado
  static Future<bool> isTokenExpired(String token) async {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;

      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final expiry = DateTime.fromMillisecondsSinceEpoch(payload['exp'] * 1000);

      // Atualiza se faltar menos de 2 minutos para expirar
      return DateTime.now()
          .isAfter(expiry.subtract(const Duration(minutes: 2)));
    } catch (_) {
      return true; // Se houver erro na decodificação, assume que está expirado
    }
  }

  /// Atualiza o access token usando o refresh token (que vem da API)
  static Future<String?> refreshAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');

    if (refreshToken == null) {
      return null; // Se não tem refresh token, não podemos renovar o access token
    }

    try {
      final response = await dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/', // Endpoint para renovação
        data: {'refresh': refreshToken},
        options: Options(headers: {"Content-Type": "application/json"}),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newAccessToken = data['access']; // Novo access token
        final newRefreshToken = data['refresh']; // Novo refresh token

        // Salva os novos tokens no SharedPreferences
        await saveTokens(newAccessToken, newRefreshToken);
        return newAccessToken;
      } else {
        return null; // Se não conseguiu renovar, retorna null
      }
    } catch (e) {
      return null; // Erro ao renovar access token
    }
  }

  /// Salva o access token e o refresh token no SharedPreferences
  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    await prefs.setString('refresh_token', refreshToken);
    print("Tokens salvos com sucesso.");
  }

  /// Requisição autorizada usando o token
  static Future<Response?> authorizedRequest(
    String url, {
    String method = 'GET',
    Map<String, dynamic>? data,
  }) async {
    final token = await getToken();
    if (token == null) return null;

    try {
      return await dio.request(
        url,
        data: data,
        options: Options(
          method: method,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
    } catch (e) {
      print("Erro na requisição autorizada: $e");
      return null;
    }
  }
}
