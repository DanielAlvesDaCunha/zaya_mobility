import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart'; // Importando http

class ApiService {
  /// Método para obter o token de acesso
  Future<String> _getAccessToken() async {
    final token = await TokenService.getToken();
    if (token == null) {
      throw Exception("Token JWT não encontrado.");
    }
    return token;
  }

  /// Recupera o saldo (GET /balance).
  Future<Map<String, dynamic>> fetchBalance() async {
    try {
      final token = await _getAccessToken();
      final response = await http.get(
        Uri.parse('${UrlGlobal.baseUrl}/checkout/balance/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint("🟢 [ApiService] GET /balance");
      debugPrint("🟢 [ApiService] /balance => status: ${response.statusCode}");
      debugPrint("🟢 [ApiService] /balance => data: ${response.body}");

      if (response.statusCode == 200) {
        return jsonDecode(
            response.body); // Retorna o corpo da resposta como mapa
      } else {
        throw Exception('Erro ao carregar o saldo: ${response.statusCode}');
      }
    } catch (e, stack) {
      debugPrint("🔴 [ApiService] Erro ao carregar o saldo: $e\n$stack");
      throw Exception('Erro ao carregar o saldo: $e');
    }
  }

  /// Recupera os parâmetros do banner promocional (POST /promotional_banner_params/).
  Future<Map<String, dynamic>> fetchPromotionalBannerParams({
    required double paymentAmount,
    required String currency,
  }) async {
    try {
      final token = await _getAccessToken();
      final payload = {
        "payment_amount": paymentAmount,
        "currency": currency,
      };

      debugPrint(
          "🟢 [ApiService] POST /promotional_banner_params/ => Enviando: $payload");

      final response = await http.post(
        Uri.parse(
            '${UrlGlobal.baseUrl}/checkout/promotional_banner_params/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );

      debugPrint(
          "🟢 [ApiService] /promotional_banner_params => status: ${response.statusCode}");
      debugPrint(
          "🟢 [ApiService] /promotional_banner_params => data: ${response.body}");

      if (response.statusCode == 200) {
        return jsonDecode(
            response.body); // Retorna o corpo da resposta como mapa
      } else {
        throw Exception(
            'Erro ao carregar banner promocional: ${response.statusCode}');
      }
    } catch (e, stack) {
      debugPrint(
          "🔴 [ApiService] Erro ao carregar banner promocional: $e\n$stack");
      throw Exception('Erro ao carregar banner promocional: $e');
    }
  }
}
