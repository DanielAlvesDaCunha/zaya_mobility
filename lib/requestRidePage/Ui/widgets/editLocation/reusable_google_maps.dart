import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class ReusableGoogleMap extends StatefulWidget {
  final LatLng initialLocation; // Localização inicial
  final double initialZoom; // Zoom inicial
  final bool enableCircles; // Habilitar ou não círculos
  final double circleRadius; // Raio do círculo em km
  final Function(LatLng)? onLocationChanged; // Callback para mudanças na localização
  final LatLng? driverLocation; // Localização do motorista
  final LatLng? passengerLocation; // Localização do passageiro

  const ReusableGoogleMap({
    super.key,
    this.initialLocation = const LatLng(0, 0),
    this.initialZoom = 14.0,
    this.enableCircles = false,
    this.circleRadius = 2.0,
    this.onLocationChanged,
    this.driverLocation,
    this.passengerLocation, required Set<Polyline> polylines, required LatLng passengerDestination,
  });

  @override
  _ReusableGoogleMapState createState() => _ReusableGoogleMapState();
}

class _ReusableGoogleMapState extends State<ReusableGoogleMap> {
  late GoogleMapController _mapController;
  LatLng? _currentLocation;
  Set<Circle> _circles = {};
  Set<Marker> _markers = {}; // Marcadores para motorista e passageiro

  @override
  void initState() {
    super.initState();
    _initializeLocation();
  }

  @override
  void didUpdateWidget(covariant ReusableGoogleMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Atualiza os círculos e marcadores se necessário
    if (widget.circleRadius != oldWidget.circleRadius) {
      _updateCircle();
    }
    _updateMarkers();
  }

  Future<void> _initializeLocation() async {
    try {
      bool hasPermission = await _checkAndRequestPermission();
      if (hasPermission) {
        final position = await Geolocator.getCurrentPosition();
        _currentLocation = LatLng(position.latitude, position.longitude);

        if (_mapController != null) {
          _mapController.animateCamera(
            CameraUpdate.newLatLngZoom(_currentLocation!, widget.initialZoom),
          );
          _updateCircle();
          _updateMarkers();
        }

        if (widget.onLocationChanged != null) {
          widget.onLocationChanged!(_currentLocation!);
        }
      }
    } catch (e) {
      debugPrint("Erro ao inicializar localização: $e");
    }
  }

  Future<bool> _checkAndRequestPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  void _updateCircle() {
    if (widget.enableCircles && _currentLocation != null) {
      setState(() {
        _circles = {
          Circle(
            circleId: const CircleId("travelRadius"),
            center: _currentLocation!,
            radius: widget.circleRadius * 1000, // Raio em metros
            fillColor: Colors.blue.withOpacity(0.2),
            strokeColor: Colors.blue,
            strokeWidth: 2,
          ),
        };
      });
    }
  }

  void _updateMarkers() {
    final markers = <Marker>{};

    // Adiciona o marcador do passageiro
    if (widget.passengerLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId("passenger"),
          position: widget.passengerLocation!,
          infoWindow: const InfoWindow(title: "Passageiro"),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        ),
      );
    }

    // Adiciona o marcador do motorista
    if (widget.driverLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId("driver"),
          position: widget.driverLocation!,
          infoWindow: const InfoWindow(title: "Motorista"),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      );
    }

    setState(() {
      _markers = markers;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: widget.initialLocation,
        zoom: widget.initialZoom,
      ),
      circles: _circles,
      markers: _markers, // Exibe os marcadores
      onMapCreated: (controller) {
        _mapController = controller;
        _initializeLocation();
      },
    );
  }
}
