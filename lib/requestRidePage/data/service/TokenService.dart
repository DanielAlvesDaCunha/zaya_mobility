import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/utils/base_url.dart';

class TokenService {
  static final Dio dio = Dio();

  /// Obtém o token salvo no SharedPreferences e verifica sua validade
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('access_token');

    if (token == null || await isTokenExpired(token)) {
      token = await refreshToken();
    }
    return token;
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

  /// Atualiza o token de acesso usando o refresh token
  static Future<String?> refreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');

    if (refreshToken == null) {
      return null;
    }

    try {
      final response = await dio.post(
        '${UrlGlobal.baseUrl}/token/refresh/',
        data: {'refresh': refreshToken},
        options: Options(headers: {"Content-Type": "application/json"}),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newToken = data['access'];
        await prefs.setString('access_token', newToken);
        return newToken;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  /// Saves access and refresh tokens
  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    await prefs.setString('refresh_token', refreshToken);
    print("Tokens salvos com sucesso.");
  }
}
