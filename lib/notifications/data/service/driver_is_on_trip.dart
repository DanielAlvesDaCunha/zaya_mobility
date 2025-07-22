// Sugestão de nome de arquivo: passenger_on_trip_status_service.dart
// (Coloque no diretório apropriado, ex: lib/passengerServices/ ou lib/universalServices/)

import 'dart:convert'; // Pode ser útil para logs mais detalhados, mas não estritamente necessário aqui.
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'; // Para debugPrint
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart'; // Seu serviço de token
// Removido import de 'package:syt/utils/base_url.dart;' já que a URL completa será usada.
// Se você ainda quiser construir a URL a partir de uma base, pode reintroduzir.

class PassengerOnTripStatusService {
  // URL completa do endpoint específico para verificar se o passageiro está em viagem
  static const String _endpointUrl = '${UrlGlobal.baseUrl}/travels/passenger_is_on_travel/';

  // Instância do Dio para fazer as requisições
  static final Dio _dio = Dio();

  /// Recupera o token de acesso atual do usuário (passageiro).
  static Future<String?> _getAccessToken() async {
    // Assumindo que TokenService.getToken() retorna o token do usuário logado (que deve ser o passageiro neste contexto)
    final token = await TokenService.getToken();
    if (token == null) {
      debugPrint("[PassengerOnTripStatusService] Token não encontrado, passageiro pode não estar autenticado!");
    }
    return token;
  }

  /// Verifica se o passageiro está atualmente em uma viagem.
  /// Retorna um Map<String, dynamic> com a resposta da API.
  ///  - Se o passageiro estiver em viagem, espera-se algo como: `{"is_on_travel": true, "travel_id": XXX, ...outrosDadosDaViagem}`
  ///  - Se o passageiro NÃO estiver em viagem, a API pode retornar `{"is_on_travel": false}` ou um 404.
  ///    Este método normaliza para retornar `{"is_on_travel": false}` nesses casos.
  ///  - Retorna um mapa com `{'is_on_travel': false, 'error': 'mensagem'}` em caso de outros erros ou token inválido.
  static Future<Map<String, dynamic>> checkPassengerOnTrip() async {
    try {
      debugPrint('[PassengerOnTripStatusService] ➜ Iniciando checkPassengerOnTrip');

      final token = await _getAccessToken();
      if (token == null) {
        debugPrint('[PassengerOnTripStatusService] Token nulo. Não é possível verificar o status do passageiro.');
        return {'is_on_travel': false, 'error': 'Token não disponível'};
      }

      debugPrint('[PassengerOnTripStatusService] Fazendo GET em $_endpointUrl');
      final response = await _dio.get(
        _endpointUrl,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token', // O token identifica o passageiro
          },
          // É uma boa prática definir um timeout, descomente e ajuste se necessário
          // sendTimeout: Duration(seconds: 15),
          // receiveTimeout: Duration(seconds: 15),
        ),
      );

      debugPrint('[PassengerOnTripStatusService] StatusCode: ${response.statusCode}');
      if (response.data != null) {
        // Para log detalhado, se necessário:
        // final String prettyPrintedJson = JsonEncoder.withIndent('  ').convert(response.data);
        // debugPrint('[PassengerOnTripStatusService] Response Data: $prettyPrintedJson');
        debugPrint('[PassengerOnTripStatusService] Response Data: ${response.data}');
      }

      if (response.statusCode == 200) {
        // API retornou sucesso, o corpo da resposta deve indicar o status
        if (response.data is Map<String, dynamic>) {
          // Retorna os dados diretamente, que devem conter `is_on_travel`
          return response.data as Map<String, dynamic>;
        } else {
          debugPrint('[PassengerOnTripStatusService] Resposta inesperada da API (não é um mapa): ${response.data}');
          return {'is_on_travel': false, 'error': 'Resposta inesperada da API'};
        }
      }
      // Algumas APIs podem retornar 404 para "não encontrado" ou "não em viagem"
      // Se sua API fizer isso para indicar "não em viagem", trate como um sucesso funcional.
      else if (response.statusCode == 404) {
        debugPrint('[PassengerOnTripStatusService] API retornou 404, assumindo que o passageiro não está em viagem.');
        return {'is_on_travel': false, 'message': 'Passenger not on any trip (404)'};
      }
      else {
        debugPrint('[PassengerOnTripStatusService] Erro ao verificar status do passageiro: ${response.statusCode} - ${response.statusMessage}');
        return {'is_on_travel': false, 'error': 'Erro HTTP ${response.statusCode}: ${response.statusMessage}'};
      }
    } on DioException catch (e) {
      debugPrint('[PassengerOnTripStatusService] DioException ao verificar status do passageiro: ${e.message}');
      if (e.response != null) {
        debugPrint('[PassengerOnTripStatusService] DioException Response Status: ${e.response?.statusCode}');
        debugPrint('[PassengerOnTripStatusService] DioException Response Data: ${e.response?.data}');
        // Se a API retornar 404 (não em viagem) e Dio tratar como erro:
        if (e.response?.statusCode == 404) {
          debugPrint('[PassengerOnTripStatusService] DioException com 404, assumindo que não está em viagem.');
          return {'is_on_travel': false, 'message': 'Passenger not on any trip (DioException 404)'};
        }
        // Retorna detalhes do erro da resposta, se disponíveis
        return {
          'is_on_travel': false,
          'error': 'Erro Dio: ${e.response?.statusCode}',
          'details': e.response?.data ?? e.message
        };
      }
      // Erro de rede ou outro erro Dio sem resposta do servidor
      return {'is_on_travel': false, 'error': 'Erro de comunicação: ${e.message}'};
    } catch (e) {
      debugPrint('[PassengerOnTripStatusService] Exceção desconhecida ao verificar status do passageiro: $e');
      return {'is_on_travel': false, 'error': 'Exceção desconhecida: $e'};
    }
  }
}