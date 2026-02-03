import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class PassengerStatusService {
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  // O método _getAccessToken() foi removido.

  /// Consulta se o passageiro está em viagem ativa.
  /// Retorna um Map com os dados da viagem ou null em caso de erro ou se não estiver em viagem.
  static Future<Map<String, dynamic>?> isPassengerOnTravel() async {
    debugPrint("Chamando isPassengerOnTravel()...");
    const url = '${UrlGlobal.baseUrl}/travels/passenger_is_on_travel/';

    try {
      // 2. A lógica de obter token e adicionar headers foi removida.
      // 3. A chamada agora usa Dio, que é interceptado pelo AuthInterceptor.
      final response = await _dio.get(url);

      debugPrint('Resposta da API - status: ${response.statusCode}');
      debugPrint('Resposta da API - body: ${response.data}');

      // Se a resposta for 200 e os dados forem um mapa, retornamos os dados.
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return response.data;
      }
      
      // Para qualquer outro status (incluindo 404), consideramos que não está em viagem.
      return null;

    } on DioException catch (e) {
      // 4. Tratamento de erro específico para Dio.
      // O interceptor já trata o 401. Se a API retornar 404, Dio o tratará como um erro.
      if (e.response?.statusCode == 404) {
        debugPrint('isPassengerOnTravel: Passageiro não está em viagem (404).');
        return null;
      }
      debugPrint('Erro na chamada isPassengerOnTravel(): ${e.response?.data ?? e.message}');
      return null;
    }
  }
}
