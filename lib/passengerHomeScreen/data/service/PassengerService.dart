import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:syt/drawer/data/service/AuthService.dart';
import 'package:syt/universalServices/TokenService.dart';
import 'package:syt/utils/base_url.dart';
// IMPORTANTE: se for usar TokenService daqui em diante

class PassengerService {
  /// Obter token de acesso atual
  static Future<String?> _getAccessToken() async {
    // Se quiser unificar tudo com TokenService.getToken(), comente a linha abaixo e descomente a seguinte
    // return await TokenService.getToken();
    return await TokenService.getToken();
  }

  /// Solicita uma viagem (com retentativa de token)
  static Future<Map<String, dynamic>> requestTravel({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    String? vehicleCategory,
  }) async {
    // 1) Aponte para o seu endpoint real aqui:
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');

    // 2) Construa o payload
    final Map<String, dynamic> payload = {
      'initial_latitude': initialLatitude,
      'initial_longitude': initialLongitude,
      'final_latitude': finalLatitude,
      'final_longitude': finalLongitude,
      'max_distance': maxDistance,
    };
    // só adiciona se não for nulo e não for vazio
    if (vehicleCategory != null && vehicleCategory.isNotEmpty) {
      payload['vehicle_category'] = vehicleCategory;
    }

    debugPrint('requestTravel - Payload: ${jsonEncode(payload)}');
    try {
      // 4) Pegue o token e dispare a requisição
      String? token = await _getAccessToken();
      if (token == null) {
        throw Exception("Token JWT não encontrado.");
      }

      var response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      debugPrint('requestTravel - Status Code: ${response.statusCode}');
      debugPrint('requestTravel - Body: ${response.body}');

      // 5) Se 401, tente refresh e reenvie
      if (response.statusCode == 401 ||
          response.body.contains('token_not_valid')) {
        debugPrint('token expirado. tentando refresh…');
        await TokenService.getToken();
        token = await _getAccessToken();
        response = await http.post(
          url,
          headers: {
            "Content-Type": "application/json",
            "Authorization": "Bearer $token",
          },
          body: jsonEncode(payload),
        );
        debugPrint('requestTravel (retry) - Status: ${response.statusCode}');
        debugPrint('requestTravel (retry) - Body: ${response.body}');
      }

      // 6) Retorne mesmo em 400 para tratar no caller
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 400) {
        return data;
      } else {
        throw Exception(
            "Erro ao solicitar viagem: ${response.statusCode} – ${response.body}");
      }
    } catch (e) {
      // nunca interrompe o fluxo, apenas devolve um map com 'error'
      return {'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> requestTravelComfort({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
  }) async {
    return await requestTravel(
      initialLatitude: initialLatitude,
      initialLongitude: initialLongitude,
      finalLatitude: finalLatitude,
      finalLongitude: finalLongitude,
      maxDistance: maxDistance,
      vehicleCategory: 'SytComf',
    );
  }

  /// 2) Verifica se o passageiro já está em uma corrida ativa
  static Future<Map<String, dynamic>> getCurrentTrip() async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');
    try {
      String? token = await _getAccessToken();
      if (token == null) throw Exception('Token JWT não encontrado.');

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);
      // Retorna JSON mesmo em erros (ex: 404 se não houver corrida)
      return data is Map<String, dynamic> ? data : {'error': data};
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  /// Confirmar corrida com motorista selecionado
  static Future<Map<String, dynamic>> acceptTrip({
    required int chosenDriverId,
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    required String vehicleCategory, //  ← novo arg
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');

    final payload = {
      "chosen_driver_id": chosenDriverId,
      "max_distance": maxDistance,
      "initial_longitude": initialLongitude,
      "initial_latitude": initialLatitude,
      "final_longitude": finalLongitude,
      "final_latitude": finalLatitude,
      'vehicle_category': vehicleCategory, //  ← envia ao backend
    };

    debugPrint('acceptTrip - Payload: ${jsonEncode(payload)}');

    try {
      final token = await _getAccessToken();
      if (token == null) {
        debugPrint('Erro: Token JWT não encontrado.');
        throw Exception("Token JWT não encontrado.");
      }

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      debugPrint('acceptTrip - Status Code: ${response.statusCode}');
      debugPrint('acceptTrip - Body: ${response.body}');
      debugPrint('acceptTrip - Payload: ${jsonEncode(payload)}');
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao confirmar corrida: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint('acceptTrip - Erro: $e');
      return {"error": e.toString()};
    }
  }

  static Future<Map<String, dynamic>> updatePassengerLocation({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');

    final payload = {
      "max_distance": maxDistance,
      "initial_latitude": initialLatitude,
      "initial_longitude": initialLongitude,
      "final_latitude": finalLatitude,
      "final_longitude": finalLongitude,
    };

    debugPrint('Enviando localização do passageiro: $payload');

    try {
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception(
            "Token JWT não encontrado. O usuário não está autenticado.");
      }

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      debugPrint('Resposta da API - Status Code: ${response.statusCode}');
      debugPrint('Resposta da API - Body: ${response.body}');

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao atualizar localização do passageiro: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("Erro ao conectar com a API: $e");
      return {"error": e.toString()};
    }
  }

  static Future<Map<String, dynamic>> cancelSolicitation({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    required bool travelIsCancelled,
    String? vehicleCategory, // ← torna opcional aqui
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');

    final payload = <String, dynamic>{
      "max_distance": maxDistance,
      "initial_latitude": initialLatitude,
      "initial_longitude": initialLongitude,
      "final_latitude": finalLatitude,
      "final_longitude": finalLongitude,
      "travel_is_cancelled": travelIsCancelled,
      if (vehicleCategory != null) // ← só adiciona se não for nulo
        "vehicle_category": vehicleCategory,
    };

    debugPrint('Enviando localização do passageiro: $payload');

    try {
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception(
            "Token JWT não encontrado. O usuário não está autenticado.");
      }

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      debugPrint('Resposta da API - Status Code: ${response.statusCode}');
      debugPrint('Resposta da API - Body: ${response.body}');

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao atualizar localização do passageiro: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("Erro ao conectar com a API: $e");
      return {"error": e.toString()};
    }
  }

  /// Busca os endereços favoritos do passageiro
  static Future<List<Map<String, dynamic>>>
      getPassengerFavoriteAddresses() async {
    final url = Uri.parse(
        'https://empresas.syt.pt/api/travels/passenger_favorite_address/');

    try {
      final token = await _getAccessToken();
      if (token == null) {
        debugPrint('Erro: Token JWT não encontrado.');
        throw Exception("Token JWT não encontrado.");
      }

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({}), // Enviando um objeto vazio como body
      );

      debugPrint(
          'getPassengerFavoriteAddresses - Status Code: ${response.statusCode}');
      debugPrint('getPassengerFavoriteAddresses - Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) {
          return List<Map<String, dynamic>>.from(data);
        } else if (data is Map<String, dynamic> &&
            data.containsKey('addresses')) {
          return List<Map<String, dynamic>>.from(data['addresses']);
        } else {
          return [];
        }
      } else {
        debugPrint(
            'Erro ao buscar endereços favoritos: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      debugPrint('Erro ao buscar endereços favoritos: $e');
      return [];
    }
  }

  /// Verifica se o passageiro está atualmente em uma viagem ativa
  static Future<Map<String, dynamic>> checkIfPassengerIsOnTravel() async {
    final url =
        Uri.parse('${UrlGlobal.baseUrl}/travels/passenger_is_on_travel/');
    try {
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception("Token JWT não encontrado.");
      }

      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      debugPrint('checkIfPassengerIsOnTravel - Status: ${response.statusCode}');
      debugPrint('checkIfPassengerIsOnTravel - Body: ${response.body}');

      final data = jsonDecode(response.body);
      return data is Map<String, dynamic> ? data : {'error': data};
    } catch (e) {
      debugPrint('Erro em checkIfPassengerIsOnTravel: $e');
      return {'error': e.toString()};
    }
  }
}
