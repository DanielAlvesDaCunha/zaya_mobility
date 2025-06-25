import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

Future<Map<String, String>> getAddressComponentsFromLatLng(
    double lat, double lng) async {
  const String apiKey = '[TOMTOM_API_KEY]'; // Substitua pela sua chave da API TomTom

  final url = Uri.parse(
    'https://api.tomtom.com/search/2/reverseGeocode/$lat,$lng.json'
    '?key=$apiKey'
    '&radius=100'       // metros – ajustável
    '&language=pt-BR',  // pt-PT se preferir
  );

  try {
    final response = await http.get(url);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      // A resposta fica em addresses[0].address
      if (data['addresses'] != null && data['addresses'].isNotEmpty) {
        final addr = data['addresses'][0]['address'];
        debugPrint("Componentes retornados: ${jsonEncode(addr)}");

        return {
          'street'      : addr['streetName']   ?? '',
          'streetNumber': addr['streetNumber'] ?? '',
          'locality'    : addr['municipality'] ?? '',
          'postalCode'  : addr['postalCode']   ?? '',
          'country'     : addr['country']      ?? '',
        };
      }
    } else {
      debugPrint(
          "Erro TomTom reverse geocode: ${response.statusCode} - ${response.body}");
    }
  } catch (e) {
    debugPrint("Exceção TomTom reverse geocode: $e");
  }

  return {};
}
