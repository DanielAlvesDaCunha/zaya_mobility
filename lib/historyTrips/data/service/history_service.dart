import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class HistoryService {
  static const String _baseUrl =
      '${UrlGlobal.baseUrl}/travels/passenger_travel_history/';

  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  /// Retorna o histórico de viagens do passageiro.
  static Future<List<dynamic>?> getTravelHistory() async {
    try {
      // 2. A lógica de obter token e adicionar headers foi removida.
      // O interceptor cuidará da autenticação automaticamente.
      final response = await _dio.get(_baseUrl);

      debugPrint(
          '[HistoryService] StatusCode: ${response.statusCode} | Data: ${response.data}');

      if (response.statusCode == 200) {
        final data = response.data;
        if (data != null && data['travels'] is List) {
          return data["travels"] as List<dynamic>;
        }
        return []; // Retorna lista vazia se a chave não existir
      } else {
        return null;
      }
    } on DioException catch (e) {
      // 3. Tratamento de erro específico para Dio.
      debugPrint('Erro ao obter histórico de viagens: ${e.response?.data ?? e.message}');
      return null;
    }
  }
}

