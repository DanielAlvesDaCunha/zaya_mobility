import 'dart:async';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syt/passengerHomeScreen/data/service/PassengerService.dart';
import 'package:syt/requestRidePage/Ui/widgets/driver/motorista_sheet.dart';
import 'package:syt/requestRidePage/data/service/passenger_status.dart';

typedef DriversCallback = void Function(List<Map<String, dynamic>> drivers);
typedef StatusCallback = void Function(
  PassengerStatus status,
  Map<String, dynamic> response,
);

enum PassengerStatus {
  searching,
  driversFound,
  waitingResponse,
  inTrip,
}

class PassengerRequestManager {
  Timer? _searchTimer;
  Timer? _statusTimer;
  DriverRefusedCallback? _onDriverRefused;
  bool _isCancelled = false;

  /* ───────────────────────────── helpers ───────────────────────────── */

  void _resetCancelFlag() => _isCancelled = false;

  /* ───────────────────────── timers: cancel / dispose ──────────────── */

  void setOnDriverRefusedCallback(DriverRefusedCallback callback) {
    _onDriverRefused = callback;
  }

  void cancelAll() {
    _isCancelled = true;
    _searchTimer?.cancel();
    _statusTimer?.cancel();
    _searchTimer = _statusTimer = null;
  }

  void dispose() => cancelAll();

  /* ───────────────────────────── searching ─────────────────────────── */

  Future<void> startSearching({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
    int maxDrivers = 3,
    required DriversCallback onDriversFound, required Null Function(dynamic err) onError,
  }) async {
    _resetCancelFlag();

    _searchTimer?.cancel();
    _searchTimer = null;

    Future<void> buscarMotoristas() async {
      final response = await PassengerService.requestTravel(
        initialLatitude: origin.latitude,
        initialLongitude: origin.longitude,
        finalLatitude: destination.latitude,
        finalLongitude: destination.longitude,
        maxDistance: 5000,
        vehicleCategory: vehicleCategory,
      );

      if (response is Map<String, dynamic>) {
        final pd = response['passenger'];
        if (pd is Map<String, dynamic> && pd['available_drivers'] != null) {
          // Verificação de tipo para pd
          final allDrivers = (pd['available_drivers'] as List)
              .cast<Map<String, dynamic>>()
              .where((d) => d['driver_id'] != null && d['driver_name'] != null)
              .toList();

          if (allDrivers.isNotEmpty) {
            onDriversFound(allDrivers.take(maxDrivers).toList());
          }
        }
      }
    }

    await buscarMotoristas(); // busca imediata

    _searchTimer = Timer.periodic(
      const Duration(seconds: 5),
      (t) async {
        if (_isCancelled) {
          t.cancel();
          return;
        }
        await buscarMotoristas();
      },
    );
  }

  /* ───────────────────────────── confirm ───────────────────────────── */

  // DENTRO DA CLASSE PassengerRequestManager

// Adicionar membros para guardar os detalhes da viagem atual para o polling
  LatLng? _pollingOrigin;
  LatLng? _pollingDestination;
  String? _pollingVehicleCategory;
// int? _pollingTravelId; // Se o travel_id for retornado por acceptTrip e requestTravel puder usá-lo

  Future<void> confirmDriver({
    required int driverId,
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
    required StatusCallback onStatusChanged,
    required Function(String? errorMessage)? onError,
  }) async {
    try {
      // guarda dados que o polling precisa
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

      // ─── verificação de saldo insuficiente (HTTP-402 ou mensagem) ───
      if (response is Map<String, dynamic>) {
        final errorMsg = (response['error'] ?? response['message'])
                ?.toString()
                .toLowerCase() ??
            '';

        if (errorMsg.contains('402') ||
            errorMsg.contains('saldo insuficiente') ||
            errorMsg.contains('insufficient')) {
          onError?.call('Saldo insuficiente para realizar a viagem.');
          return; // aborta sem iniciar polling
        }
      }

      // Se chegou aqui, segue o fluxo normal
      _resetCancelFlag();

      startStatusPolling(
        // ou startStatusMonitoring
        onStatusChanged: onStatusChanged,
        pollingInterval: const Duration(seconds: 4),
        handleDetailedStates: true,
      );
    } catch (e) {
      onError?.call(e.toString());
    }
  }

  void startStatusPolling({
    required StatusCallback onStatusChanged,
    required Duration pollingInterval,
    bool handleDetailedStates = true,
  }) {
    _resetCancelFlag();
    _statusTimer?.cancel();

    _statusTimer = Timer.periodic(pollingInterval, (timer) async {
      if (_isCancelled) {
        timer.cancel();
        return;
      }

      // Verifica se temos os parâmetros para chamar requestTravel
      if (_pollingOrigin == null ||
          _pollingDestination == null ||
          _pollingVehicleCategory == null) {
        print(
            "PassengerRequestManager: Parâmetros de polling ausentes. Cancelando polling.");
        onStatusChanged(
            PassengerStatus.searching, {"error": "Polling parameters missing"});
        timer.cancel();
        return;
      }

      // **CHAMANDO requestTravel PARA POLLING DE STATUS**
      final dynamic statusRespRaw = await PassengerService.requestTravel(
        initialLatitude: _pollingOrigin!.latitude,
        initialLongitude: _pollingOrigin!.longitude,
        finalLatitude: _pollingDestination!.latitude,
        finalLongitude: _pollingDestination!.longitude,
        maxDistance:
            5000, // Ou um valor que indique "apenas status" se a API suportar
        vehicleCategory: _pollingVehicleCategory!,
        // Se requestTravel puder receber um travel_id para apenas obter status, seria ideal:
        // travelId: _pollingTravelId,
      );

      final Map<String, dynamic>? statusResp =
          statusRespRaw is Map<String, dynamic> ? statusRespRaw : null;
      Map<String, dynamic>? passengerDataNode;

      if (statusResp != null &&
          statusResp['passenger'] is Map<String, dynamic>) {
        passengerDataNode = statusResp['passenger'] as Map<String, dynamic>;
      }

      // Prioriza dados do nó 'passenger' se existir
      bool finalIsInTrip = passengerDataNode?['in_trip'] == true;
      bool finalIsWaitingDriverResponse =
          passengerDataNode?['waiting_driver_response'] == true;

      if (finalIsInTrip) {
        timer.cancel();
        onStatusChanged(PassengerStatus.inTrip, statusResp ?? {});
        return;
      }

      if (handleDetailedStates) {
        // Se a resposta de requestTravel foi inválida ou não continha o nó 'passenger' esperado
        if (statusResp == null || passengerDataNode == null) {
          onStatusChanged(PassengerStatus.searching,
              {"error": "Resposta de status inválida do requestTravel"});
          return;
        }

        if (finalIsWaitingDriverResponse) {
          onStatusChanged(PassengerStatus.waitingResponse, statusResp);
          return;
        }

        onStatusChanged(PassengerStatus.searching, statusResp);
        _onDriverRefused?.call();
      } else {
        onStatusChanged(PassengerStatus.searching, {});
      }
    });
  }
}
