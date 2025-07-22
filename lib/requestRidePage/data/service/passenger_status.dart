import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class PassengerStatusService {
  /// Obter token JWT válido
  static Future<String?> _getAccessToken() async {
    return await TokenService.getToken();
  }

  /// Consulta se passageiro está em viagem ativa
  /// Retorna Map com dados da viagem ou null em erro
  static Future<Map<String, dynamic>?> isPassengerOnTravel() async {
    print("Chamando isPassengerOnTravel()..."); // <-- DEBUG
    final url =
        Uri.parse('${UrlGlobal.baseUrl}/travels/passenger_is_on_travel/');

    try {
      String? token = await _getAccessToken();
      if (token == null) {
        throw Exception('Token JWT não encontrado.');
      }

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('Resposta da API - status: ${response.statusCode}');
      print('Resposta da API - body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          return data;
        }
      } else if (response.statusCode == 404) {
        // Passageiro não está em viagem ativa
        return null;
      }
      throw Exception('Erro na resposta da API: ${response.statusCode}');
    } catch (e) {
      print('Erro na chamada isPassengerOnTravel(): $e');
      return null;
    }
  }
}
