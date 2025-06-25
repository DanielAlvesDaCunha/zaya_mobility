// lib/services/permission_service.dart
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  // Função para solicitar permissão de contatos
  Future<bool> requestContactsPermission() async {
    print("Solicitando permissão de contatos...");
    final status = await Permission.contacts.request();
    if (status.isGranted) {
      print('Permissão de contatos concedida');
      return true;
    } else {
      print('Permissão de contatos negada');
      return false;
    }
  }

  // Função para solicitar permissão de localização
  Future<bool> requestLocationPermission() async {
    final status = await Permission.location.request();
    if (status.isGranted) {
      print('Permissão de localização concedida');
      return true;
    } else {
      print('Permissão de localização negada');
      return false;
    }
  }

  Future<LatLng?> getCurrentPosition() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      print('Erro ao obter localização: $e');
      return null;
    }
  }

  // Monitora a posição em tempo real
  Stream<LatLng> getPositionStream() {
    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10, // Atualiza ao mover 10 metros
    );

    return Geolocator.getPositionStream(locationSettings: locationSettings).map(
        (Position position) => LatLng(position.latitude, position.longitude));
  }
}
