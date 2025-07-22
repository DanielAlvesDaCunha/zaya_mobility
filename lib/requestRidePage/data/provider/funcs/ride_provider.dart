import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:syt/requestRidePage/Ui/widgets/custom_markers_widgets.dart';

class RideProviderA with ChangeNotifier {
  LatLng? originPosition;
  LatLng? destinationPosition;
  GoogleMapController? mapController;

  Set<Marker> markers = {};
  Set<Polyline> polylines = {};
  Set<Circle> circles = {};

  LatLng? _lastOrig;
  LatLng? _lastDest;
  List<LatLng>? _lastRoutePoints;
  DateTime? _lastRouteTime;
  bool _isFetching = false;
  Future<void> initializeRealTimeLocation() async {
    try {
      debugPrint("[RideProvider] Solicitando posição atual...");
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      debugPrint(
          "[RideProvider] Posição obtida: ${position.latitude}, ${position.longitude}");
      final LatLng currentLocation =
          LatLng(position.latitude, position.longitude);

      originPosition = currentLocation;
      debugPrint(
          "[RideProvider] originPosition atualizado para: $originPosition");

      if (mapController != null) {
        mapController!
            .animateCamera(CameraUpdate.newLatLngZoom(currentLocation, 15));
        debugPrint("[RideProvider] Câmera animada para: $currentLocation");
      }

      notifyListeners(); // Fundamental para atualizar a UI
    } catch (e) {
      debugPrint(
          "[RideProvider] ERRO AO OBTER LOCALIZAÇÃO: $e"); // Verifique este erro!
    }
  }

  Future<void> initializeRoute(
      String? originAddress, String? destinationAddress) async {
    debugPrint("[RideRequestProvider] Inicializando rota...");

    if (originPosition == null && originAddress != null) {
      originPosition = await getCoordinatesFromAddress(originAddress);
    }
    if (destinationPosition == null && destinationAddress != null) {
      destinationPosition = await getCoordinatesFromAddress(destinationAddress);
    }

    if (originPosition != null && destinationPosition != null) {
      debugPrint(
          "[RideRequestProvider] Origem e destino definidos, atualizando mapa...");
      await updateMarkersAndCircles();
      await Future.delayed(const Duration(milliseconds: 500));
      await fetchRoute();
    } else {
      debugPrint("[RideRequestProvider] Erro ao definir origem/destino.");
    }

    notifyListeners();
  }

  void _applyPolyline(List<LatLng> routeCoords) {
    polylines = {
      Polyline(
        polylineId: const PolylineId('tomtom_route'),
        points: routeCoords,
        color: Colors.blue,
        width: 5,
      ),
    };

    // centraliza câmera
    mapController?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            routeCoords.map((p) => p.latitude).reduce(min),
            routeCoords.map((p) => p.longitude).reduce(min),
          ),
          northeast: LatLng(
            routeCoords.map((p) => p.latitude).reduce(max),
            routeCoords.map((p) => p.longitude).reduce(max),
          ),
        ),
        50,
      ),
    );

    notifyListeners();
  }

  /// Agora reposiciona a câmera + redesenha marcadores, círculos e rota
  Future<void> restoreMapState() async {
    if (originPosition == null || destinationPosition == null) return;

    await updateMarkersAndCircles();

    // já temos rota em cache? então só desenha.
    final sameRoute =
        _lastOrig == originPosition && _lastDest == destinationPosition;
    if (sameRoute && _lastRoutePoints != null) {
      _applyPolyline(_lastRoutePoints!);
      return;
    }

    await fetchRoute(); // só se precisar
  }

  Future<LatLng?> getCoordinatesFromAddress(String address) async {
    try {
      List<Location> locations = await locationFromAddress(address);
      if (locations.isNotEmpty) {
        final loc = locations.first;
        return LatLng(loc.latitude, loc.longitude);
      }
    } catch (e) {
      debugPrint('Erro ao converter endereço: $e');
    }
    return null;
  }

  Future<void> updateMarkersAndCircles() async {
    debugPrint("🔄 [RideRequestProvider] Atualizando marcadores e círculos...");
    markers.clear();
    circles.clear();

    final customMarkers = CustomMarkersWidget(
      originPosition: originPosition,
      destinationPosition: destinationPosition,
    );
    final updatedMarkers = await customMarkers.setCustomMarkers();
    markers.addAll(updatedMarkers);

    debugPrint("✅ [RideRequestProvider] Marcadores e círculos atualizados.");
    notifyListeners();
  }

  Future<void> fetchRoute() async {
    if (_isFetching) {
      debugPrint('⏳ fetchRoute já em andamento – ignorado');
      return;
    }

    if (originPosition == null || destinationPosition == null) return;

    final sameRoute =
        _lastOrig == originPosition && _lastDest == destinationPosition;
    final recentlyAsked = _lastRouteTime != null &&
        DateTime.now().difference(_lastRouteTime!) < const Duration(seconds: 3);

    if (sameRoute && _lastRoutePoints != null && recentlyAsked) {
      _applyPolyline(_lastRoutePoints!);
      return;
    }

    _isFetching = true; // ← trava
    try {
      final apiKey = dotenv.env['TOMTOM_API_KEY']!;
      final url = Uri.parse(
        'https://api.tomtom.com/routing/1/calculateRoute/'
        '${originPosition!.latitude},${originPosition!.longitude}:'
        '${destinationPosition!.latitude},${destinationPosition!.longitude}'
        '/json?key=$apiKey&routeType=fastest&routeRepresentation=polyline',
      );
      debugPrint('🔗 TomTom URL → $url');

      final res = await http.get(url);
      debugPrint('📋 TomTom response [${res.statusCode}]');

      if (res.statusCode != 200) return;

      final data = json.decode(res.body);
      final points = (data['routes'][0]['legs'][0]['points'] as List)
          .map<LatLng>((pt) => LatLng(pt['latitude'], pt['longitude']))
          .toList();

      _lastOrig = originPosition;
      _lastDest = destinationPosition;
      _lastRoutePoints = points;
      _lastRouteTime = DateTime.now();

      _applyPolyline(points);
    } catch (e) {
      debugPrint('❌ fetchRoute erro: $e');
    } finally {
      _isFetching = false; // ← destrava
    }
  }

  Future<void> recalculateRoute() async {
    markers.clear();
    circles.clear();
    polylines.clear();

    if (originPosition != null && destinationPosition != null) {
      await updateMarkersAndCircles();
      await fetchRoute();
      mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(originPosition!, 15),
      );
      notifyListeners();
    }
  }
}
