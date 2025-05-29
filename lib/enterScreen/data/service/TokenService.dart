import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/login/Ui/LoginPassenger.dart';
import 'package:syt/main.dart';  // navigatorKey
import 'package:syt/utils/base_url.dart';

class TokenService {
  static final Dio dio = Dio();
  static bool _isRedirecting = false;

  /// Deve ser chamado na inicialização da app
  static void initialize() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (DioError err, handler) {
          if (err.response?.statusCode == 401) {
            _redirectToLoginOnce();
          }
          handler.next(err);
        },
      ),
    );
  }

  /// Retorna token válido, renova se necessário
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('access_token');

    if (token == null || await isTokenExpired(token)) {
      token = await refreshAccessToken();
    }
    return token;
  }

  static Future<bool> isTokenExpired(String token) async {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final expiry =
          DateTime.fromMillisecondsSinceEpoch(payload['exp'] * 1000);
      return DateTime.now().isAfter(
        expiry.subtract(const Duration(minutes: 2)),
      );
    } catch (_) {
      return true;
    }
  }

  static Future<String?> refreshAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');
    if (refreshToken == null) return null;

    try {
      final response = await dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/',
        data: {'refresh': refreshToken},
        options: Options(
          headers: {'Content-Type': 'application/json'},
        ),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newAccess = data['access'] as String;
        final newRefresh = data['refresh'] as String;
        await saveTokens(newAccess, newRefresh);
        return newAccess;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> saveTokens(
    String accessToken,
    String refreshToken,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    await prefs.setString('refresh_token', refreshToken);
  }

  static void _redirectToLoginOnce() {
    if (_isRedirecting) return;
    _isRedirecting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginPassenger()),
      );
    });
  }
}