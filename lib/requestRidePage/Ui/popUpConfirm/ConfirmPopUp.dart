import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Limiar máximo entre a posição **atual** do passageiro e o ponto escolhido
/// (origem ou destino).  Valores acima disso exigem confirmação explícita.
const int kDistanceThresholdMeters = 25;

/// Calcula a distância (em metros) entre dois pontos
double _calcDistanceMeters(LatLng a, LatLng b) =>
    Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude);

/// Mostra um diálogo pedindo confirmação caso o ponto esteja “longe”.
///
/// Retorna `true` se o usuário desejar continuar, ou `false` se cancelar.
Future<bool> confirmIfFar({
  required BuildContext context,
  required LatLng? currentLocation,
  required LatLng? chosenPoint,
  int thresholdMeters = kDistanceThresholdMeters,
}) async {
  // Se falta alguma coordenada, não bloqueia o fluxo.
  if (currentLocation == null || chosenPoint == null) return true;

  final meters = _calcDistanceMeters(currentLocation, chosenPoint);
  final isFar = meters > thresholdMeters;

  if (!isFar) return true; // tudo perto: segue direto

  return await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Endereço distante'),
          content: Text(
            'O endereço selecionado está a mais de '
            '$thresholdMeters m da sua localização atual.\n'
            'Deseja continuar mesmo assim?',
          ),
          actions: [
            TextButton(
              child: const Text('Cancelar'),
              onPressed: () => Navigator.pop(context, false),
            ),
            ElevatedButton(
              child: const Text('Continuar'),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ) ??
      false; // Se o usuário fechar a caixa, considera “cancelar”
}
