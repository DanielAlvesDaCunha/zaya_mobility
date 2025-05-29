import 'dart:math';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:syt/requestRidePage/Ui/widgets/CustomMarkersWidget.dart';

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
      await getRoutePoints(originPosition!, destinationPosition!);
    }
  }

  /// Alteramos o retorno do método para Future<List<LatLng>>
  Future<List<LatLng>> getRoutePoints(LatLng origin, LatLng destination) async {
    final String url =
        'https://maps.googleapis.com/maps/api/directions/json?origin=${origin.latitude},${origin.longitude}&destination=${destination.latitude},${destination.longitude}&key=$apiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          String encodedPoints = data['routes'][0]['overview_polyline']['points'];
          List<LatLng> routePoints = _decodePolyline(encodedPoints);

          polylines = {
            Polyline(
              polylineId: const PolylineId('route'),
              points: routePoints,
              color: Colors.blue,
              width: 4,
            ),
          };

          return routePoints;
        }
      }
    } catch (e) {
      debugPrint("Erro ao buscar rota: $e");
    }
    return [];
  }

  Future<LatLng?> getCoordinatesFromAddress(String address) async {
    final String url =
        'https://maps.googleapis.com/maps/api/geocode/json?address=$address&key=$apiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          final location = data['results'][0]['geometry']['location'];
          return LatLng(location['lat'], location['lng']);
        }
      }
    } catch (e) {
      debugPrint("Erro ao buscar coordenadas: $e");
    }
    return null;
  }

  Future<String> getAddressFromLatLng(double latitude, double longitude) async {
    final String url =
        'https://maps.googleapis.com/maps/api/geocode/json?latlng=$latitude,$longitude&key=$apiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          return data['results'][0]['formatted_address'];
        }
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