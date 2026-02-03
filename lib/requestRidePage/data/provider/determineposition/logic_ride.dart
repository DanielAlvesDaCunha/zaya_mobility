import 'dart:math';

import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:syt/requestRidePage/Ui/widgets/custom_markers_widgets.dart';

class RideRequestLogic {
  final String apiKey;
  late LatLng initialPosition;
  LatLng? originPosition;
  LatLng? destinationPosition;
  LatLng? updatedPosition; // Nova posição após edição
  Set<Polyline> polylines = {};
  Set<Marker> markers = {};
  GoogleMapController? mapController;

  RideRequestLogic({required this.apiKey}) {
    initialPosition = const LatLng(0, 0);
  }

  get context => null;
  
  Future<void> initializeLocation(TextEditingController originController) async {
    try {
      Position position = await _determinePosition();
      String address = await getAddressFromLatLng(position.latitude, position.longitude);
      originController.text = address;
      initialPosition = LatLng(position.latitude, position.longitude);
      originPosition = initialPosition;
      await updateMarkers();
      mapController?.animateCamera(CameraUpdate.newLatLng(initialPosition));
    } catch (e) {
      debugPrint("Erro ao inicializar localização: $e");
    }
  }

  Future<void> editLocation({
    required bool isOrigin,
    required TextEditingController originController,
    required TextEditingController destinationController,
    required BuildContext context,
    required Widget Function(LatLng, String) mapEditPageBuilder,
  }) async {
    LatLng initialLocation = isOrigin ? (originPosition ?? initialPosition) : (destinationPosition ?? initialPosition);

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => mapEditPageBuilder(
          initialLocation,
          isOrigin ? 'Editar Origem' : 'Editar Destino',
        ),
      ),
    );

    if (result != null) {
      final updatedAddress = result['address'];
      final updatedLocation = result['location'];

      updatedPosition = updatedLocation; // Atualiza posição editada

      if (isOrigin) {
        originController.text = updatedAddress;
        originPosition = updatedLocation;
      } else {
        destinationController.text = updatedAddress;
        destinationPosition = updatedLocation;
      }

      await updateMarkers();
      mapController?.animateCamera(
        CameraUpdate.newLatLng(isOrigin ? originPosition! : destinationPosition!),
      );
    }
  }

  Future<void> updateMarkers() async {
    final customMarkers = CustomMarkersWidget(
      originPosition: originPosition,
      destinationPosition: destinationPosition,
    );
    markers = await customMarkers.setCustomMarkers();

    if (originPosition != null && destinationPosition != null) {
      // Chama getRoutePoints para obter a rota entre origem e destino
    }
  }

 

  Future<String> getAddressFromLatLng(double latitude, double longitude) async {
  try {
    List<Placemark> placemarks = await placemarkFromCoordinates(latitude, longitude);

    if (placemarks.isNotEmpty) {
      Placemark place = placemarks[0];

      String street = place.thoroughfare ?? '';
      String streetNumber = place.subThoroughfare ?? '';
      String city = place.locality ?? '';
      String postalCode = place.postalCode ?? '';
      String country = place.country ?? '';

      // Evita duplicação do número se já estiver no nome da rua
      if (streetNumber.isNotEmpty && street.contains(streetNumber)) {
        streetNumber = '';
      }

      String fullStreet = streetNumber.isNotEmpty ? "$street $streetNumber" : street;

      // Cria a lista de componentes do endereço
      final addressParts = [
        fullStreet,
        city,
        postalCode,
        country,
      ];

      // Filtra componentes vazios e junta com ", "
      return addressParts.where((part) => part.isNotEmpty).join(', ');
    }
  } catch (e) {
    debugPrint("Erro ao buscar endereço: $e");
  }
  return "Endereço não encontrado";
}

  Future<Position> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      throw Exception("Serviço de localização desativado.");
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception("Permissão de localização negada.");
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception("Permissão de localização permanentemente negada.");
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int shift = 0, result = 0;
      int b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1F) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1F) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }

    return points;
  }

  double calculateDistance(LatLng start, LatLng end) {
    const double earthRadius = 6371; // Raio da Terra em km
    final double dLat = (end.latitude - start.latitude) * (3.14159265359 / 180.0);
    final double dLon = (end.longitude - start.longitude) * (3.14159265359 / 180.0);

    final double a = 
      (1 - cos(dLat)) / 2 +
      cos(start.latitude * (3.14159265359 / 180.0)) *
      cos(end.latitude * (3.14159265359 / 180.0)) *
      (1 - cos(dLon)) / 2;

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c; // Retorna a distância em km
  }
}