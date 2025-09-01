// Sugestão de nome de arquivo: passenger_on_trip_status_service.dart
// (Coloque no diretório apropriado, ex: lib/passengerServices/ ou lib/universalServices/)

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'; // Para debugPrint
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class PassengerOnTripStatusService {
  // URL completa do endpoint específico para verificar se o passageiro está em viagem
  static const String _endpointUrl =
      '${UrlGlobal.baseUrl}/travels/passenger_is_on_travel/';

  // Instância do Dio com o interceptor para fazer as requisições
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }
  // O método _getAccessToken foi removido.

  /// Verifica se o passageiro está atualmente em uma viagem.
  /// Retorna um Map<String, dynamic> com a resposta da API.
  ///  - Se o passageiro estiver em viagem, espera-se algo como: `{"is_on_travel": true, "travel_id": XXX, ...outrosDadosDaViagem}`
  ///  - Se o passageiro NÃO estiver em viagem, a API pode retornar `{"is_on_travel": false}` ou um 404.
  ///    Este método normaliza para retornar `{"is_on_travel": false}` nesses casos.
  ///  - Retorna um mapa com `{'is_on_travel': false, 'error': 'mensagem'}` em caso de outros erros.
  static Future<Map<String, dynamic>> checkPassengerOnTrip() async {
    try {
      debugPrint(
          '[PassengerOnTripStatusService] ➜ Iniciando checkPassengerOnTrip');

      // A busca de token e a adição de headers foram removidas.
      // O AuthInterceptor cuidará disso automaticamente.
      debugPrint('[PassengerOnTripStatusService] Fazendo GET em $_endpointUrl');
      final response = await _dio.get(_endpointUrl);

      debugPrint(
          '[PassengerOnTripStatusService] StatusCode: ${response.statusCode}');
      debugPrint(
          '[PassengerOnTripStatusService] Response Data: ${response.data}');

      if (response.statusCode == 200) {
        if (response.data is Map<String, dynamic>) {
          return response.data as Map<String, dynamic>;
        } else {
          debugPrint(
              '[PassengerOnTripStatusService] Resposta inesperada da API (não é um mapa): ${response.data}');
          return {'is_on_travel': false, 'error': 'Resposta inesperada da API'};
        }
      }
      // O DioException tratará a maioria dos erros, mas mantemos o 404 por segurança
      // caso a API o retorne como um status de sucesso funcional.
      else if (response.statusCode == 404) {
        debugPrint(
            '[PassengerOnTripStatusService] API retornou 404, assumindo que o passageiro não está em viagem.');
        return {
          'is_on_travel': false,
          'message': 'Passenger not on any trip (404)'
        };
      } else {
        debugPrint(
            '[PassengerOnTripStatusService] Erro ao verificar status do passageiro: ${response.statusCode} - ${response.statusMessage}');
        return {
          'is_on_travel': false,
          'error': 'Erro HTTP ${response.statusCode}: ${response.statusMessage}'
        };
      }
    } on DioException catch (e) {
      debugPrint(
          '[PassengerOnTripStatusService] DioException ao verificar status do passageiro: ${e.message}');
      if (e.response != null) {
        if (e.response?.statusCode == 404) {
          debugPrint(
              '[PassengerOnTripStatusService] DioException com 404, assumindo que não está em viagem.');
          return {
            'is_on_travel': false,
            'message': 'Passenger not on any trip (DioException 404)'
          };
        }
        return {
          'is_on_travel': false,
          'error': 'Erro Dio: ${e.response?.statusCode}',
          'details': e.response?.data ?? e.message
        };
      }
      return {
        'is_on_travel': false,
        'error': 'Erro de comunicação: ${e.message}'
      };
    } catch (e) {
      debugPrint(
          '[PassengerOnTripStatusService] Exceção desconhecida ao verificar status do passageiro: $e');
      return {'is_on_travel': false, 'error': 'Exceção desconhecida: $e'};
    }
  }
}
