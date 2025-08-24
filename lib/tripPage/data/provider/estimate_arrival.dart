import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// Estima o tempo de chegada usando TomTom Routing API.
class EstimatedArrivalProvider extends ChangeNotifier {
  // ───────── State ─────────
  String _estimatedTime = 'Calculando…';
  String get estimatedTime => _estimatedTime;

  // ✅ NOVO: Variável para guardar o valor bruto em segundos.
  int? _estimatedDurationInSeconds;
  
  // ✅ NOVO: Getter público para a TripPage usar.
  // Retorna um valor alto por padrão para evitar falsos positivos.
  int get estimatedDurationInSeconds => _estimatedDurationInSeconds ?? 9999;


  DateTime? _lastFetch;
  bool _isFetching = false;
  final Duration _cooldown = const Duration(seconds: 30);

  // ───────── Helpers ─────────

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

    if (minutes < 1) {
      return 'Menos de 1 min';
    }
    if (minutes < 60) {
      return '$minutes min';
    }
    
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (rem == 0) return '$hours h';
    return '$hours h ${rem} min';
  }

  // ───────── API Call ─────────
  Future<void> fetchEstimatedArrivalTime(LatLng start, LatLng end) async {
    final now = DateTime.now();
    if (_lastFetch != null && now.difference(_lastFetch!) < _cooldown) return;
    if (_isFetching) return;

    if (_calculateDistance(start, end) < 50) {
      _estimatedTime = 'Menos de 1 min';
      // ✅ ALTERADO: Define um valor baixo para os segundos para a lógica funcionar.
      _estimatedDurationInSeconds = 30; // 30 segundos
      notifyListeners();
      return;
    }

    debugPrint('TomTom API: Calculando rota de $start para $end');
    final apiKey = dotenv.env['TOMTOM_API_KEY'] ?? '';
    if (apiKey.isEmpty) {
      _estimatedTime = 'Erro: Chave da API ausente';
      _estimatedDurationInSeconds = null; // ✅ ALTERADO: Limpa os segundos em caso de erro.
      notifyListeners();
      return;
    }

    _isFetching = true;

    final url = Uri.https(
      'api.tomtom.com',
      '/routing/1/calculateRoute/${start.latitude},${start.longitude}:${end.latitude},${end.longitude}/json',
      {
        'key': apiKey,
        'routeRepresentation': 'summaryOnly',
        'traffic': 'true',
      },
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final secs =
            data['routes']?[0]?['summary']?['travelTimeInSeconds'] as int?;

        // ✅ ALTERADO: Guarda o valor bruto em segundos ANTES de formatar.
        _estimatedDurationInSeconds = secs;

        _estimatedTime =
            (secs != null) ? _formatSeconds(secs) : 'Duração indisponível';
      } else {
        _estimatedTime = 'Calculando…';
        _estimatedDurationInSeconds = null; // ✅ ALTERADO: Limpa os segundos em caso de erro.
        debugPrint(
            'TomTom API Error [${response.statusCode}]: ${response.body}');
      }
    } catch (e) {
      _estimatedTime = 'Erro de conexão';
      _estimatedDurationInSeconds = null; // ✅ ALTERADO: Limpa os segundos em caso de erro.
      debugPrint('TomTom API Exception: $e');
    } finally {
      _lastFetch = DateTime.now();
      _isFetching = false;
      notifyListeners();
    }
  }
}