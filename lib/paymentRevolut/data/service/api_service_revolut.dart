import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class ApiService {
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }
  
  // O método _getAccessToken() foi removido.

  /// Recupera o saldo (GET /balance).
  Future<Map<String, dynamic>> fetchBalance() async {
    try {
      // 2. A lógica de obter token e adicionar headers foi removida.
      final response = await _dio.get('${UrlGlobal.baseUrl}/checkout/balance/');

      debugPrint("🟢 [ApiService] GET /balance");
      debugPrint("🟢 [ApiService] /balance => status: ${response.statusCode}");
      debugPrint("🟢 [ApiService] /balance => data: ${response.data}");

      if (response.statusCode == 200) {
        // Dio já decodifica o JSON, então não é necessário jsonDecode.
        return response.data;
      } else {
        throw Exception('Erro ao carregar o saldo: ${response.statusCode}');
      }
    } on DioException catch (e, stack) {
      // 3. Tratamento de erro específico para Dio.
      debugPrint("🔴 [ApiService] Erro ao carregar o saldo: ${e.response?.data}\n$stack");
      throw Exception('Erro ao carregar o saldo: ${e.message}');
    }
  }

  /// Recupera os parâmetros do banner promocional (POST /promotional_banner_params/).
  Future<Map<String, dynamic>> fetchPromotionalBannerParams({
    required double paymentAmount,
    required String currency,
  }) async {
    try {
      final payload = {
        "payment_amount": paymentAmount,
        "currency": currency,
      };

      debugPrint(
          "🟢 [ApiService] POST /promotional_banner_params/ => Enviando: $payload");

      final response = await _dio.post(
        '${UrlGlobal.baseUrl}/checkout/promotional_banner_params/',
        data: payload,
      );

      debugPrint(
          "🟢 [ApiService] /promotional_banner_params => status: ${response.statusCode}");
      debugPrint(
          "🟢 [ApiService] /promotional_banner_params => data: ${response.data}");

      if (response.statusCode == 200) {
        return response.data;
      } else {
        throw Exception(
            'Erro ao carregar banner promocional: ${response.statusCode}');
      }
    } on DioException catch (e, stack) {
      debugPrint(
          "🔴 [ApiService] Erro ao carregar banner promocional: ${e.response?.data}\n$stack");
      throw Exception('Erro ao carregar banner promocional: ${e.message}');
    }
  }
}
