import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AddressService {
  final String apiKey;

  AddressService({required this.apiKey});

  Future<Map<String, String>> getAddressComponentsFromLatLng(
      double lat, double lng) async {
    final url =
        'https://maps.googleapis.com/maps/api/geocode/json?latlng=$lat,$lng&key=$apiKey';

    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      // Se "results" não está vazio, parseia os address_components
      if (data['results'] != null && data['results'].isNotEmpty) {
        final addressComponents = data['results'][0]['address_components'];
        debugPrint("Componentes retornados: ${jsonEncode(addressComponents)}");

        String street = '';
        String streetNumber = '';
        String locality = '';
        String postalCode = '';
        String country = '';

        for (var component in addressComponents) {
          final List types = component['types'];
          if (types.contains('street_number')) {
            streetNumber = component['long_name'];
          } else if (types.contains('route')) {
            street = component['long_name'];
          } else if (types.contains('locality')) {
            locality = component['long_name'];
          } else if (types.contains('postal_code')) {
            postalCode = component['long_name'];
          } else if (types.contains('country')) {
            country = component['long_name'];
          }
        }

        return {
          'street': street,
          'streetNumber': streetNumber,
          'locality': locality,
          'postalCode': postalCode,
          'country': country,
        };
      }
    }

    return {};
  }
}
