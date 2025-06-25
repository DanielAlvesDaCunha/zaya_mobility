import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class EstimatedArrivalProvider extends ChangeNotifier {
  String _estimatedTime = "Calculando...";
  DateTime? _lastFetch;
  bool _isFetching = false;
  final Duration _cooldown = const Duration(seconds: 30);

  String get estimatedTime => _estimatedTime;

  double _calculateDistance(LatLng start, LatLng end) {
    const double earthRadius = 6371000;
    final double dLat = (end.latitude - start.latitude) * (pi / 180);
    final double dLon = (end.longitude - start.longitude) * (pi / 180);
    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(start.latitude * (pi / 180)) *
            cos(end.latitude * (pi / 180)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  String _formatSeconds(int seconds) {
    final minutes = seconds ~/ 60;
    if (minutes < 1) return 'Menos de 1 min';
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (remainder == 0) return '$hours h';
    return '$hours h $remainder min';
  }

  Future<void> fetchEstimatedArrivalTime(LatLng start, LatLng end) async {
    // --- INÍCIO DA DEPURAÇÃO ---
    debugPrint("[PROVIDER-DEBUG] 1. 'fetchEstimatedArrivalTime' foi chamada.");
    debugPrint("[PROVIDER-DEBUG]    - Ponto de Partida (Motorista): $start");
    debugPrint("[PROVIDER-DEBUG]    - Ponto de Chegada (Passageiro): $end");

    final now = DateTime.now();
    if (_lastFetch != null && now.difference(_lastFetch!) < _cooldown) {
      debugPrint("[PROVIDER-DEBUG] 2. Saindo por COOLDOWN.");
      return;
    }
    if (_isFetching) {
      debugPrint("[PROVIDER-DEBUG] 2. Saindo porque já existe uma requisição em andamento (isFetching).");
      return;
    }

    if (_calculateDistance(start, end) < 50) {
      _estimatedTime = 'Menos de 1 min';
      debugPrint("[PROVIDER-DEBUG] 2. Saindo por PROXIMIDADE (<50m).");
      notifyListeners();
      return;
    }

    _isFetching = true;
    debugPrint("[PROVIDER-DEBUG] 3. 'isFetching' definido como true. Preparando para chamar a API.");
    
    final apiKey = dotenv.env['TOMTOM_API_KEY'] ?? '';
    if (apiKey.isEmpty) {
      _estimatedTime = "Erro: Chave da API ausente";
      _isFetching = false;
      debugPrint("[PROVIDER-DEBUG] ERRO: Chave da API não encontrada.");
      notifyListeners();
      return;
    }

    final url = Uri.https(
      'api.tomtom.com',
      '/routing/1/calculateRoute/${start.latitude},${start.longitude}:${end.latitude},${end.longitude}/json',
      {'key': apiKey, 'routeRepresentation': 'summaryOnly', 'traffic': 'true', 'travelMode': 'car'},
    );
    
    debugPrint("[PROVIDER-DEBUG] 4. Chamando API na URL: $url");

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 15));
      debugPrint("[PROVIDER-DEBUG] 5. Resposta da API recebida com status: ${response.statusCode}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final secs = data['routes']?[0]?['summary']?['travelTimeInSeconds'] as int?;
        _estimatedTime = secs != null ? _formatSeconds(secs) : "Duração indisponível";
        debugPrint("[PROVIDER-DEBUG] 6. Sucesso! Tempo estimado: $_estimatedTime");
      } else {
        _estimatedTime = "Indisponível";
        debugPrint("[PROVIDER-DEBUG] 6. Erro HTTP! Status: ${response.statusCode}, Corpo: ${response.body}");
      }
    } catch (e) {
      _estimatedTime = "Erro de conexão";
      debugPrint("[PROVIDER-DEBUG] 6. EXCEÇÃO CAPTURADA: $e");
    } finally {
      _lastFetch = DateTime.now();
      _isFetching = false;
      debugPrint("[PROVIDER-DEBUG] 7. Bloco FINALLY executado. 'isFetching' definido como false.");
      notifyListeners();
    }
  }
}