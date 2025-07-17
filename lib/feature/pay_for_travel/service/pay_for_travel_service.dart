import 'dart:convert';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/TokenService.dart'; // Supondo que você tenha este serviço
import 'package:syt/utils/base_url.dart';

/// Classe de resultado para padronizar as respostas do serviço.
class PayForTravelResult {
  final String status;
  final Map<String, dynamic>? data;
  final String? errorMessage;

  PayForTravelResult({required this.status, this.data, this.errorMessage});
}

class PayForTravelService {
  /// Obtém o token JWT válido do serviço de token.
  static Future<String?> _getAccessToken() async {
    // Em um app real, você obteria isso de um AuthProvider ou de um armazenamento seguro.
    return await TokenService.getToken();
  }

  /// Realiza a chamada POST para o endpoint pay_for_the_travel.
  ///
  /// Este método encapsula a lógica de comunicação com a API e retorna
  /// um objeto [PayForTravelResult] padronizado.
  static Future<PayForTravelResult> callPayForTravelApi({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    print("Chamando PayForTravelService.callPayForTravelApi()...");

    try {
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception('Token JWT não encontrado. O usuário pode não estar autenticado.');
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

      if (response.statusCode == 201 && responseData.containsKey('checkout_url')) {
        return PayForTravelResult(status: 'NEEDS_EXTERNAL_PAYMENT', data: responseData);
      } 
      else if (response.statusCode == 200 && responseData['has_balance'] == true) {
        return PayForTravelResult(status: 'SUCCESS_HAS_BALANCE');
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
