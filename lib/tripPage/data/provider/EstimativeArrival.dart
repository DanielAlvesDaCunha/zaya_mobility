import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class EstimatedArrivalProvider extends ChangeNotifier {
  String _estimatedTime = "Calculando...";
  DateTime? _lastFetch; // ← NOVO
  bool _isFetching = false; // ← NOVO
  Duration _cooldown = const Duration(seconds: 30);

  String get estimatedTime => _estimatedTime;

  Future<void> fetchEstimatedArrivalTime(LatLng start, LatLng end) async {
    final now = DateTime.now();

    // 1) Se ainda está em cooldown, retorna imediatamente
    if (_lastFetch != null && now.difference(_lastFetch!) < _cooldown) return;
    // 2) Evita sobreposição
    if (_isFetching) return;

    _isFetching = true;
    final apiKey = dotenv.env['TOMTOM_API_KEY'] ?? '';
    if (apiKey.isEmpty) {
      _estimatedTime = "Erro: chave TomTom ausente";
      _isFetching = false;
      notifyListeners();
      return;
    }

    final url = Uri.parse(
      'https://api.tomtom.com/routing/1/calculateRoute/'
      '${start.latitude},${start.longitude}:'
      '${end.latitude},${end.longitude}/json'
      '?key=$apiKey'
      '&routeRepresentation=summaryOnly'
      '&traffic=true'
      '&travelMode=car'
      '&departureTime=now',
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final secs = data['routes']?[0]?['summary']?['travelTimeInSeconds'];
        _estimatedTime = secs is int ? _formatSeconds(secs) : "Sem duração";
      } else {
        _estimatedTime = "Erro HTTP: ${response.statusCode}";
      }
    } catch (e) {
      _estimatedTime = "Exceção: $e";
    } finally {
      _lastFetch = DateTime.now(); // marca horário
      _isFetching = false;
      notifyListeners();
    }
  }

  /// Converte segundos → "Xm" ou "X h Y m".
  String _formatSeconds(int seconds) {
    final minutes = seconds ~/ 60;
    if (minutes < 60) return "$minutes min";
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return "$hours h $remainder min";
  }
}
