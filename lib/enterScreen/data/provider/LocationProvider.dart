import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LocationProvider with ChangeNotifier {
  LatLng? _currentLocation;
  Stream<Position>? _positionStream;

  LatLng? get currentLocation => _currentLocation;

  // Inicializa o rastreamento de localização
  Future<void> initializeLocationTracking() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print("Serviço de localização desativado.");
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        print("Permissões de localização negadas.");
        return;
      }
    }

    _startLocationStream();
  }

  // Inicia o monitoramento de localização em tempo real
  void _startLocationStream() {
    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10, // Atualiza ao mover 10 metros
    );

    _positionStream = Geolocator.getPositionStream(locationSettings: locationSettings);
    _positionStream?.listen((Position position) {
      _currentLocation = LatLng(position.latitude, position.longitude);
      notifyListeners(); // Atualiza os widgets que dependem desse provider
    });
  }

 
}
