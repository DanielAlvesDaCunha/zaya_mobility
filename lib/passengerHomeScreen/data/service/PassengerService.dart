import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class PassengerService {
  /// Obtém o token de acesso usando o serviço centralizado.
  static Future<String?> _getAccessToken() async {
    return await TokenService.getToken();
  }

  /// Solicita uma viagem. A lógica de refresh de token é gerida pelo TokenService.
  static Future<Map<String, dynamic>> requestTravel({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    String? vehicleCategory,
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');
    final Map<String, dynamic> payload = {
      'initial_latitude': initialLatitude,
      'initial_longitude': initialLongitude,
      'final_latitude': finalLatitude,
      'final_longitude': finalLongitude,
      'max_distance': maxDistance,
    };
    if (vehicleCategory != null && vehicleCategory.isNotEmpty) {
      payload['vehicle_category'] = vehicleCategory;
    }

    debugPrint('requestTravel - Payload: ${jsonEncode(payload)}');
    try {
      // Pede um token válido. Se o atual estiver expirado, o TokenService renova-o.
      String? token = await _getAccessToken();
      if (token == null) {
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

      debugPrint('requestTravel - Status Code: ${response.statusCode}');
      debugPrint('requestTravel - Body: ${response.body}');

      // ✅ A LÓGICA DE RETRY FOI REMOVIDA.
      // Se a resposta for 401, o TokenService já tentou o refresh e falhou,
      // o que significa que o refresh token é inválido e o logout já foi acionado.

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 400) {
        return data;
      } else {
        throw Exception(
            "Erro ao solicitar viagem: ${response.statusCode} – ${response.body}");
      }
    } catch (e) {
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

  /// Verifica se o passageiro já está em uma corrida ativa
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
    required String vehicleCategory,
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');

    final payload = {
      "chosen_driver_id": chosenDriverId,
      "max_distance": maxDistance,
      "initial_longitude": initialLongitude,
      "initial_latitude": initialLatitude,
      "final_longitude": finalLongitude,
      "final_latitude": finalLatitude,
      'vehicle_category': vehicleCategory,
    };

    try {
      final token = await _getAccessToken();
      if (token == null) {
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

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao confirmar corrida: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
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

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao atualizar localização do passageiro: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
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
    String? vehicleCategory,
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/distance/');

    final payload = <String, dynamic>{
      "max_distance": maxDistance,
      "initial_latitude": initialLatitude,
      "initial_longitude": initialLongitude,
      "final_latitude": finalLatitude,
      "final_longitude": finalLongitude,
      "travel_is_cancelled": travelIsCancelled,
      if (vehicleCategory != null)
        "vehicle_category": vehicleCategory,
    };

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

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao atualizar localização do passageiro: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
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
        throw Exception("Token JWT não encontrado.");
      }

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({}),
      );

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
        return [];
      }
    } catch (e) {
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

      debugPrint('checkIfPassengerIsOnTravel - Requesting: ${url.toString()}');
      final response = await http.get(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      debugPrint('checkIfPassengerIsOnTravel - Status Code: ${response.statusCode}');
      debugPrint('checkIfPassengerIsOnTravel - Body: ${response.body}');
      
      final data = jsonDecode(response.body);
      return data is Map<String, dynamic> ? data : {'error': data};
    } catch (e) {
      debugPrint('checkIfPassengerIsOnTravel - Error: ${e.toString()}');
      return {'error': e.toString()};
    }
  }
}