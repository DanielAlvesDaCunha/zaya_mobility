import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

/// Classe de resultado para padronizar as respostas do serviço.
class PayForTravelResult {
  final String status;
  final Map<String, dynamic>? data;
  final String? errorMessage;

  PayForTravelResult({required this.status, this.data, this.errorMessage});
}

class PayForTravelService {
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  // O método _getAccessToken() foi removido.

  /// Realiza a chamada POST para o endpoint pay_for_the_travel.
  static Future<PayForTravelResult> callPayForTravelApi({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    debugPrint("Chamando PayForTravelService.callPayForTravelApi()...");

    try {
      // 2. A lógica de obter token e adicionar headers foi removida.

      const url = '${UrlGlobal.baseUrl}/checkout/pay_for_the_travel/';
      final body = {
        "max_distance": 1000,
        "vehicle_category": vehicleCategory,
        "initial_longitude": origin.longitude,
        "initial_latitude": origin.latitude,
        "final_longitude": destination.longitude,
        "final_latitude": destination.latitude,
        "currency": "EUR"
      };

      // 3. A chamada agora usa Dio. O interceptor cuidará do token.
      final response = await _dio.post(url, data: body);
      final responseData = response.data; // Dio já decodifica o JSON.

      debugPrint('Resposta da API - status: ${response.statusCode}');
      debugPrint('Resposta da API - body: ${response.data}');

      if (response.statusCode == 200) {
        if (responseData.containsKey('checkout_url')) {
          return PayForTravelResult(
              status: 'NEEDS_EXTERNAL_PAYMENT', data: responseData);
        } else if (responseData.containsKey('has_balance') &&
            responseData['has_balance'] == true) {
          return PayForTravelResult(
              status: 'SUCCESS_HAS_BALANCE', data: responseData);
        } else {
          return PayForTravelResult(
              status: 'ERROR', errorMessage: 'Resposta inesperada do servidor.');
        }
      } else {
        // Este bloco pode não ser mais necessário, pois o interceptor trata o 401.
        // Mantido por segurança para outros códigos de erro.
        final errorMessage = responseData['error'] ??
            responseData['response'] ??
            'Erro desconhecido da API.';
        return PayForTravelResult(status: 'ERROR', errorMessage: errorMessage);
      }
    } on DioException catch (e) {
      // 4. Tratamento de erro específico para Dio.
      debugPrint('Erro na chamada callPayForTravelApi(): ${e.response?.data ?? e.message}');
      // O interceptor já tentará renovar o token em caso de 401.
      // Se ainda assim falhar, o erro chegará aqui.
      return PayForTravelResult(
          status: 'ERROR',
          errorMessage: e.response?.data['error'] ??
              'Falha de conexão. Verifique sua internet.');
    }
  }
}
