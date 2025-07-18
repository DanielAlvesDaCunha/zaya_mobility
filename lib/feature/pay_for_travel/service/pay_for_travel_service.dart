import 'dart:convert';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/TokenService.dart';
import 'package:syt/utils/base_url.dart';

/// Classe de resultado para padronizar as respostas do serviço.
class PayForTravelResult {
  final String status;
  final Map<String, dynamic>? data;
  final String? errorMessage;

  PayForTravelResult({required this.status, this.data, this.errorMessage});
}

class PayForTravelService {
  static Future<String?> _getAccessToken() async {
    return await TokenService.getToken();
  }

  /// Realiza a chamada POST para o endpoint pay_for_the_travel.
  static Future<PayForTravelResult> callPayForTravelApi({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    print("Chamando PayForTravelService.callPayForTravelApi()...");

    try {
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception('Token JWT não encontrado.');
      }

      final url = Uri.parse('${UrlGlobal.baseUrl}/checkout/pay_for_the_travel/');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
      final body = json.encode({
        "max_distance": 1000,
        "vehicle_category": vehicleCategory,
        "initial_longitude": origin.longitude,
        "initial_latitude": origin.latitude,
        "final_longitude": destination.longitude,
        "final_latitude": destination.latitude,
        "currency": "EUR"
      });

      final response = await http.post(url, headers: headers, body: body);
      final responseData = json.decode(response.body);

      print('Resposta da API - status: ${response.statusCode}');
      print('Resposta da API - body: ${response.body}');

      if (response.statusCode == 200) {
        // Cenário 1: SUCESSO, mas o usuário NÃO TEM SALDO.
        // A API retorna um objeto com 'checkout_url'.
        if (responseData.containsKey('checkout_url')) {
          return PayForTravelResult(status: 'NEEDS_EXTERNAL_PAYMENT', data: responseData);
        }
        // Cenário 2: SUCESSO, e o usuário TEM SALDO.
        // A API retorna um objeto com 'has_balance': true.
        else if (responseData.containsKey('has_balance') && responseData['has_balance'] == true) {
          return PayForTravelResult(status: 'SUCCESS_HAS_BALANCE');
        }
        // Cenário de fallback para uma resposta 200 inesperada.
        else {
          return PayForTravelResult(status: 'ERROR', errorMessage: 'Resposta inesperada do servidor.');
        }
      } 
      else if (response.statusCode == 401) {
         return PayForTravelResult(status: 'ERROR', errorMessage: 'Sessão expirada. Faça login novamente.');
      }
      else {
        final errorMessage = responseData['error'] ?? responseData['response'] ?? 'Erro desconhecido da API.';
        return PayForTravelResult(status: 'ERROR', errorMessage: errorMessage);
      }

    } catch (e) {
      print('Erro na chamada callPayForTravelApi(): $e');
      return PayForTravelResult(status: 'ERROR', errorMessage: 'Falha de conexão. Verifique sua internet.');
    }
  }
}
