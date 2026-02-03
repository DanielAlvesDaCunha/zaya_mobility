// requestRidePage/data/provider/funcs/insertPassenger/passenger_request_manager.dart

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
  String? _pollingPassengerName; // <-- MUDANÇA: Usando Nome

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

      debugPrint("[PassengerRequestManager] Chamando findDrivers()..."); 

      try {
        final response = await PassengerService.requestTravel(
          initialLatitude: origin.latitude,
          initialLongitude: origin.longitude,
          finalLatitude: destination.latitude,
          finalLongitude: destination.longitude,
          maxDistance: 5000,
          vehicleCategory: vehicleCategory,
        );

        debugPrint("[PassengerRequestManager] Resposta do backend (findDrivers): $response");

        if (response['passenger']?['available_drivers'] != null) {
          final allDrivers =
              (response['passenger']['available_drivers'] as List)
                  .cast<Map<String, dynamic>>()
                  .where((d) => d['driver_id'] != null && d['driver_name'] != null)
                  .toList();

          debugPrint("[PassengerRequestManager] Motoristas encontrados: ${allDrivers.length}"); 

          if (allDrivers.isNotEmpty) {
            onDriversFound(allDrivers.take(maxDrivers).toList());
            return true;
          }
        }
      } catch (e) {
        debugPrint("[PassengerRequestManager] ERRO em findDrivers: $e");
        onError(e);
      }
      
      debugPrint("[PassengerRequestManager] findDrivers a retornar 'false'."); 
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
    required String passengerName, 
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
      _pollingPassengerName = passengerName;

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
      if (_isCancelled ||
          _pollingOrigin == null ||
          _pollingDestination == null ||
          _pollingVehicleCategory == null ||
          _pollingPassengerName == null) {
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
        Map<String, dynamic>? myPassengerInfo;

        if (driverStatus != null) {
          if (driverStatus['passenger'] != null &&
              driverStatus['passenger']['name'] == _pollingPassengerName) {
            myPassengerInfo = driverStatus['passenger'];
          } else if (driverStatus['current_passenger'] != null &&
              driverStatus['current_passenger']['name'] == _pollingPassengerName) {
            myPassengerInfo = driverStatus['current_passenger'];
          }
        } else if (response['passenger'] != null && 
                   response['passenger']['name'] == _pollingPassengerName) {
          myPassengerInfo = response['passenger'];
        }

        if (myPassengerInfo != null) {
          final bool inTrip = myPassengerInfo['in_trip'] == true;
          final bool isQueued = myPassengerInfo['queued'] == true;
          final bool isWaiting = myPassengerInfo['waiting_driver_response'] == true;

          if (inTrip) {
            timer.cancel();
            onStatusChanged(PassengerStatus.inTrip, response);
            return;
          }

          if (isQueued) {
            // Não cancela o timer, pois o status pode mudar para inTrip
            onStatusChanged(PassengerStatus.queued, response);
            return;
          }

          if (isWaiting) {
            onStatusChanged(PassengerStatus.waitingResponse, response);
            return;
          }
          
          // ⭐ LÓGICA DE RECUSA ⭐
          // Se não estamos em viagem, na fila, ou esperando, mas o objeto do passageiro ainda existe
          // e há motoristas disponíveis, isso significa que o motorista recusou.
          if (!inTrip && !isQueued && !isWaiting && response['passenger']?['available_drivers'] != null) {
             onStatusChanged(PassengerStatus.searching, response);
             return;
          }

        } else if (response['passenger']?['available_drivers'] != null) {
          // Caso de segurança se o objeto do passageiro desaparecer completamente.
          onStatusChanged(PassengerStatus.searching, response);
        }
      } catch (e) {
        debugPrint("PassengerRequestManager: Erro no polling: $e");
      }
    });
  }
}