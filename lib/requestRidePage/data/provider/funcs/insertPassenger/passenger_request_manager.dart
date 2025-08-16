import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syt/passengerHomeScreen/data/service/PassengerService.dart';

// --- DEFINIÇÕES DE CALLBACKS E ENUM ---

/// Callback para notificar sobre motoristas encontrados.
typedef DriversCallback = void Function(List<Map<String, dynamic>> drivers);

/// Callback para notificar sobre mudanças de status da viagem.
typedef StatusCallback = void Function(
    PassengerStatus status, Map<String, dynamic> response);

/// Callback para notificar quando um motorista recusa a corrida.
typedef DriverRefusedCallback = void Function();

/// Enum que representa os possíveis estados da solicitação de viagem do passageiro.
enum PassengerStatus {
  searching, // Procurando motoristas
  driversFound, // Motoristas foram encontrados
  waitingResponse, // Aguardando o motorista escolhido aceitar
  queued, // Motorista aceitou, mas está terminando outra corrida
  inTrip, // Viagem em andamento
}

class PassengerRequestManager {
  Timer? _searchTimer;
  Timer? _statusTimer;
  DriverRefusedCallback? _onDriverRefused;
  bool _isCancelled = false;

  // Detalhes da viagem atual para uso no polling de status
  LatLng? _pollingOrigin;
  LatLng? _pollingDestination;
  String? _pollingVehicleCategory;

  /* ───────────────────────────── Helpers ───────────────────────────── */

  void _resetCancelFlag() => _isCancelled = false;

  void setOnDriverRefusedCallback(DriverRefusedCallback callback) {
    _onDriverRefused = callback;
  }

  /* ─────────────────── Controle de Timers (Cancelar/Dispose) ─────────────────── */

  void cancelAll() {
    _isCancelled = true;
    _searchTimer?.cancel();
    _statusTimer?.cancel();
    _searchTimer = null;
    _statusTimer = null;
  }

  void dispose() => cancelAll();

  /* ─────────────────── Lógica de Busca por Motoristas ─────────────────── */

  Future<void> startSearching({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
    int maxDrivers = 3,
    required DriversCallback onDriversFound,
    required Function(dynamic err) onError,
  }) async {
    _resetCancelFlag();
    _searchTimer?.cancel();

    Future<bool> findDrivers() async {
      if (_isCancelled) return false;

      try {
        final response = await PassengerService.requestTravel(
          initialLatitude: origin.latitude,
          initialLongitude: origin.longitude,
          finalLatitude: destination.latitude,
          finalLongitude: destination.longitude,
          maxDistance: 5000,
          vehicleCategory: vehicleCategory,
        );

        if (response['passenger']?['available_drivers'] != null) {
          final allDrivers =
              (response['passenger']['available_drivers'] as List)
                  .cast<Map<String, dynamic>>()
                  .where((d) => d['driver_id'] != null && d['driver_name'] != null)
                  .toList();

          if (allDrivers.isNotEmpty) {
            onDriversFound(allDrivers.take(maxDrivers).toList());
            return true;
          }
        }
      } catch (e) {
        onError(e);
      }
      return false;
    }

    final bool driversFoundInitially = await findDrivers();

    if (!driversFoundInitially && !_isCancelled) {
      _searchTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
        if (_isCancelled || await findDrivers()) {
          timer.cancel();
        }
      });
    }
  }

  /* ────────────────── Lógica de Confirmação e Polling de Status ────────────────── */

  Future<void> confirmDriver({
    required int driverId,
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
    required StatusCallback onStatusChanged,
    required Function(String? errorMessage)? onError,
  }) async {
    try {
      _pollingOrigin = origin;
      _pollingDestination = destination;
      _pollingVehicleCategory = vehicleCategory;

      final response = await PassengerService.acceptTrip(
        chosenDriverId: driverId,
        initialLatitude: origin.latitude,
        initialLongitude: origin.longitude,
        finalLatitude: destination.latitude,
        finalLongitude: destination.longitude,
        maxDistance: 5000,
        vehicleCategory: vehicleCategory,
      );

      if (response['error'] != null ||
          response['message']?.toLowerCase().contains('saldo insuficiente')) {
        onError?.call('Saldo insuficiente para realizar a viagem.');
        return;
      }

      _resetCancelFlag();
      startStatusPolling(
        onStatusChanged: onStatusChanged,
        pollingInterval: const Duration(seconds: 4),
      );
    } catch (e) {
      onError?.call(e.toString());
    }
  }

  void startStatusPolling({
    required StatusCallback onStatusChanged,
    required Duration pollingInterval,
  }) {
    _resetCancelFlag();
    _statusTimer?.cancel();

    _statusTimer = Timer.periodic(pollingInterval, (timer) async {
      if (_isCancelled) {
        timer.cancel();
        return;
      }

      if (_pollingOrigin == null ||
          _pollingDestination == null ||
          _pollingVehicleCategory == null) {
        timer.cancel();
        return;
      }

      try {
        final response = await PassengerService.requestTravel(
          initialLatitude: _pollingOrigin!.latitude,
          initialLongitude: _pollingOrigin!.longitude,
          finalLatitude: _pollingDestination!.latitude,
          finalLongitude: _pollingDestination!.longitude,
          maxDistance: 5000,
          vehicleCategory: _pollingVehicleCategory!,
        );

        final driverStatus = response['driver_status'];
        final passengerInfo = response['passenger'] ?? driverStatus?['passenger'];

        if (passengerInfo != null) {
          // --- LÓGICA DE STATUS CORRIGIDA ---

          // 1. Corrida ativa (estado final)
          if (passengerInfo['in_trip'] == true) {
            timer.cancel();
            onStatusChanged(PassengerStatus.inTrip, response);
            return;
          }

          // 2. Corrida em fila (motorista aceitou, mas está noutra viagem)
          final bool isQueued = (passengerInfo['queued'] == true) ||
                                (driverStatus != null &&
                                 driverStatus['in_trip'] == true &&
                                 passengerInfo['in_trip'] == false);

          if (isQueued) {
            onStatusChanged(PassengerStatus.queued, response);
            return; // Continua no polling, mas notifica a UI que está em fila
          }

          // 3. Aguardando a primeira aceitação do motorista
          if (passengerInfo['waiting_driver_response'] == true) {
            onStatusChanged(PassengerStatus.waitingResponse, response);
            return;
          }

          // 4. Se o motorista aceitou mas ainda não está em viagem (e não está em fila), mantém o estado de espera
          if (response['passenger']?['available_drivers'] == null) {
            onStatusChanged(PassengerStatus.waitingResponse, response);
          } else {
            // 5. Se a API volta a enviar a lista de motoristas, o anterior recusou
            timer.cancel();
            onStatusChanged(PassengerStatus.searching, response);
            _onDriverRefused?.call();
          }
        } else if (response['passenger']?['available_drivers'] != null) {
          // Fallback: se não há info do passageiro mas há motoristas, volta à busca
          timer.cancel();
          onStatusChanged(PassengerStatus.searching, response);
          _onDriverRefused?.call();
        }
      } catch (e) {
        debugPrint("PassengerRequestManager: Erro no polling: $e");
      }
    });
  }
}