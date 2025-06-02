import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter_platform_interface/src/types/location.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/drawer/data/service/AuthService.dart';
import 'package:syt/enterScreen/data/service/TokenService.dart';
import 'package:syt/utils/base_url.dart';

class DriverService {
  static const String baseUrl = 'https://syt.pt/api/travels/';

  /// Fetches the passenger's current access token
  static Future<String?> _getAccessToken() async {
    return await TokenService.getToken();
  }

  static Future<Map<String, dynamic>?> getDriverLocation(int driverId) async {
    try {
      final response = await http.get(Uri.parse(
          'https://syt.pt/api/travels/driver_response_travel/?driver_id=$driverId'));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        debugPrint("Erro ao buscar localização do motorista: ${response.body}");
        return null;
      }
    } catch (e) {
      debugPrint("Erro na requisição de localização do motorista: $e");
      return null;
    }
  }

  static Future<Map<String, dynamic>> updateDriverStatus({
    required double latitude,
    required double longitude,
    required int maxDistance,
  }) async {
    final url = Uri.parse('${UrlGlobal.baseUrl}/travels/driver_find_travel/');
    final jsonData = {
      "latitude": latitude,
      "longitude": longitude,
    };

    debugPrint("Enviando atualização de status: $jsonData");

    try {
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception(
            "Token JWT não encontrado. O usuário não está autenticado.");
      }

      final response = await http.post(
        url,
        body: jsonEncode(jsonData),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      debugPrint("Resposta da API - Status Code: ${response.statusCode}");
      debugPrint("Resposta da API - Body: ${response.body}");

      if (response.statusCode == 200) {
        return {
          "status": response.statusCode,
          "body": jsonDecode(response.body),
        };
      } else {
        throw Exception(
            "Erro na API: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("Erro ao atualizar o status do motorista: $e");
      return {
        "status": 500,
        "body": {'error': e.toString()},
      };
    }
  }

  static Future<Map<String, dynamic>> insertDriverToWaitlist({
    required int driverId,
    required int maxDistance,
    required double latitude,
    required double longitude,
  }) async {
    final url =
        Uri.parse('${UrlGlobal.baseUrl}/travels/insert_driver_to_waitlist/');
    final jsonData = {
      "driver": driverId,
      "max_distance": maxDistance,
      "latitude": latitude,
      "longitude": longitude,
    };

    debugPrint("Enviando dados para a API: $jsonData");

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
        body: jsonEncode(jsonData),
      );

      if (response.statusCode == 200) {
        return {
          "status": response.statusCode,
          "body": jsonDecode(response.body),
        };
      } else if (response.statusCode == 401) {
        debugPrint("Token expirado ou inválido. Tentando renovar...");
        final newToken = await TokenService.getToken();
        if (newToken != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', newToken);
          return insertDriverToWaitlist(
            driverId: driverId,
            maxDistance: maxDistance,
            latitude: latitude,
            longitude: longitude,
          );
        } else {
          throw Exception("Não foi possível renovar o token.");
        }
      } else {
        throw Exception(
            "Erro ao enviar solicitação: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("Erro ao chamar a API: $e");
      return {
        "status": 500,
        "body": {'error': e.toString()},
      };
    }
  }

  static Future<List<LatLng>> getRouteBetweenLocations({
  required LatLng start,
  required LatLng end,
}) async {
  // 🔑  chave TomTom – deixe em .env na prática
  const String apiKey = '[TOMTOM_API_KEY]';

  final url = Uri.parse(
    'https://api.tomtom.com/routing/1/'
    'calculateRoute/'
    '${start.latitude},${start.longitude}:'
    '${end.latitude},${end.longitude}/json'
    '?key=$apiKey'
    '&traffic=true'
    '&routeRepresentation=polyline'  // devolve lista de pontos
    '&travelMode=car',
  );

  try {
    final response = await http.get(url);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      // pontos ficam em routes[0].legs[0].points
      final pointsJson = data['routes']?[0]?['legs']?[0]?['points'] as List?;

      if (pointsJson != null && pointsJson.isNotEmpty) {
        return pointsJson
            .map<LatLng>((p) => LatLng(p['latitude'], p['longitude']))
            .toList();
      } else {
        throw Exception("Nenhuma rota encontrada entre as localizações.");
      }
    } else {
      throw Exception(
          "Erro ao obter rota: ${response.statusCode} - ${response.body}");
    }
  } catch (e) {
    debugPrint("Erro ao obter rota: $e");
    return [];
  }
}

  static List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> polyline = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int shift = 0, result = 0;
      int b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      polyline.add(LatLng(lat / 1e5, lng / 1e5));
    }

    return polyline;
  }

  static Future<Map<String, dynamic>> checkDriverResponse(
      int passengerId) async {
    final url = Uri.parse(
      '${UrlGlobal.baseUrl}/travels/driver_response_travel/',
    );

    try {
      final token = await TokenService.getToken();
      if (token == null) {
        throw Exception("Token JWT não encontrado. Usuário não autenticado.");
      }

      final response = await http.post(
        url,
        body: jsonEncode({"passenger_id": passengerId}),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Erro ao consultar API: ${response.statusCode} - ${response.body}");
      }
    } catch (e) {
      debugPrint("Erro ao verificar resposta do motorista: $e");
      return {
        "error": e.toString(),
      };
    }
  }

  static Future<Map<String, dynamic>> respondToTravel({
    required int driverId,
    required int passengerId,
    required bool accept,
  }) async {
    final url =
        Uri.parse('${UrlGlobal.baseUrl}/travels/driver_response_travel/');

    final payload = {
      "driver_id": driverId,
      "passenger_id": passengerId,
      "accept": accept,
    };

    try {
      // Recuperar o token JWT
      final token = await _getAccessToken();
      if (token == null) {
        throw Exception(
            "Token JWT não encontrado. O usuário não está autenticado.");
      }

      debugPrint("Token JWT usado: $token");

      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Authorization":
              "Bearer $token", // Adicionado cabeçalho de autenticação
        },
        body: jsonEncode(payload),
      );

      debugPrint("Resposta da API - Status Code: ${response.statusCode}");
      debugPrint("Resposta da API - Body: ${response.body}");

      if (response.statusCode == 200) {
        return {
          "status": response.statusCode,
          "body": jsonDecode(response.body),
        };
      } else {
        throw Exception("Erro ao responder à corrida: ${response.body}");
      }
    } catch (e) {
      throw Exception("Erro ao conectar à API: $e");
    }
  }
}
