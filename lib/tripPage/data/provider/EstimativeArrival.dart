import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class EstimatedArrivalProvider extends ChangeNotifier {
  String _estimatedTime = "Calculando...";
  String get estimatedTime => _estimatedTime;

  /// Chama a nova Google Routes API (v2) para obter o tempo estimado de chegada.
  /// Substitui o antigo Directions API.
  Future<void> fetchEstimatedArrivalTime(LatLng start, LatLng end) async {
    final apiKey = dotenv.env['APIMAPS'] ?? '';
    if (apiKey.isEmpty) {
      _estimatedTime = "Erro na API (chave ausente)";
      notifyListeners();
      return;
    }

    // Endpoint da Routes API (v2)
    final url =
        Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes');

    // Corpo do POST em JSON
    final body = {
      "origin": {
        "location": {
          "latLng": {"latitude": start.latitude, "longitude": start.longitude}
        }
      },
      "destination": {
        "location": {
          "latLng": {"latitude": end.latitude, "longitude": end.longitude}
        }
      },
      "travelMode": "DRIVE",
      "routingPreference": "TRAFFIC_AWARE", // Exemplo: ciente do trânsito
      "languageCode": "pt-BR",
      "units": "METRIC",
      // Se quiser rotas alternativas, defina "computeAlternativeRoutes": true
    };

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': apiKey,
          // FieldMask: especifica quais campos você quer no retorno
          'X-Goog-FieldMask': 'routes.duration,routes.distanceMeters',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data["routes"] != null && data["routes"].isNotEmpty) {
          final route = data["routes"][0];
          // "duration" deve existir graças ao FieldMask 'routes.duration'
          final duration = route["duration"]; // algo como "3600s"

          if (duration is String) {
            _estimatedTime = _parseDuration(duration);
          } else {
            _estimatedTime = "Sem duração";
          }
        } else {
          _estimatedTime = "Nenhuma rota encontrada";
        }
      } else {
        _estimatedTime = "Erro HTTP: ${response.statusCode}";
      }
    } catch (e) {
      _estimatedTime = "Exceção: $e";
    }

    notifyListeners();
  }

  /// Converte a string "3600s" para "60 min" ou "1h X min"
  String _parseDuration(String durationString) {
    if (durationString.endsWith('s')) {
      final seconds = int.tryParse(durationString.replaceAll('s', '')) ?? 0;
      final minutes = seconds ~/ 60;
      if (minutes < 60) {
        return "$minutes min";
      } else {
        final hours = minutes ~/ 60;
        final remainder = minutes % 60;
        return "$hours h $remainder min";
      }
    }
    return "Desconhecido";
  }
}
