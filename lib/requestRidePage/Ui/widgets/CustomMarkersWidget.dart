import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class CustomMarkersWidget {
  final LatLng? originPosition;
  final LatLng? destinationPosition;

  CustomMarkersWidget({
    required this.originPosition,
    required this.destinationPosition,
  });

  // Cria bolinhas personalizadas
  Future<BitmapDescriptor> _createCircleIcon(Color color) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);

    const size = 37.0; // Tamanho do ícone
    final paint = Paint()..color = color;

    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      size / 2,
      paint,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ImageByteFormat.png);

    return BitmapDescriptor.fromBytes(byteData!.buffer.asUint8List());
  }

  // Atualiza os marcadores com ícones personalizados
  Future<Set<Marker>> setCustomMarkers() async {
    final markers = <Marker>{};

    if (originPosition != null) {
      final originIcon = await _createCircleIcon(Colors.blue);

      markers.add(
        Marker(
          markerId: const MarkerId('origin'),
          position: originPosition!,
          icon: originIcon,
          infoWindow: const InfoWindow(title: 'Origem'),
        ),
      );
    }

    if (destinationPosition != null) {
      final destinationIcon = await _createCircleIcon(Colors.orange);

      markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: destinationPosition!,
          icon: destinationIcon,
          infoWindow: const InfoWindow(title: 'Destino'),
        ),
      );
    }

    return markers;
  }
}
