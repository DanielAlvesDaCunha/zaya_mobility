import 'dart:async';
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

  // ✅ MÉTODO ATUALIZADO
  Future<void> startSearching({
  required LatLng origin,
  required LatLng destination,
  required String vehicleCategory,
  int maxDrivers = 3,
  required DriversCallback onDriversFound,
  required Function(dynamic err) onError,
}) async {
  _resetCancelFlag();
  _searchTimer?.cancel(); // Cancela qualquer timer anterior por segurança

  // Função interna agora retorna 'true' se encontrar motoristas
  Future<bool> findDrivers() async {
    // Se a busca já foi cancelada pelo usuário, não faz a chamada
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

      if (response is Map<String, dynamic>) {
        final passengerData = response['passenger'];
        if (passengerData is Map<String, dynamic> &&
            passengerData['available_drivers'] != null) {
          final allDrivers = (passengerData['available_drivers'] as List)
              .cast<Map<String, dynamic>>()
              .where(
                  (d) => d['driver_id'] != null && d['driver_name'] != null)
              .toList();

          if (allDrivers.isNotEmpty) {
            onDriversFound(allDrivers.take(maxDrivers).toList());
            return true; // Sucesso: motoristas encontrados
          }
        }
      }
    } catch (e) {
      onError(e);
    }
    return false; // Falha: nenhum motorista encontrado ou erro
  }

  // --- LÓGICA DE CONTROLE DO TIMER (AGORA CORRETA) ---

  // 1. Tenta encontrar motoristas uma vez.
  final bool driversFoundInitially = await findDrivers();

  // 2. SÓ cria o timer se a primeira busca NÃO encontrou ninguém.
  if (!driversFoundInitially && !_isCancelled) {
    _searchTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (_isCancelled) {
        timer.cancel();
        return;
      }
      
      // 3. O timer continua buscando e, quando encontrar, ele mesmo se cancela.
      final bool driversFoundInTimer = await findDrivers();
      if (driversFoundInTimer) {
        timer.cancel(); // Para o timer assim que encontrar motoristas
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
      // Guarda os dados da viagem para que o polling possa usá-los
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

      if (response is Map<String, dynamic>) {
        final errorMsg = (response['error'] ?? response['message'])
                ?.toString()
                .toLowerCase() ??
            '';
        if (errorMsg.contains('402') ||
            errorMsg.contains('saldo insuficiente')) {
          onError?.call('Saldo insuficiente para realizar a viagem.');
          return; // Aborta o fluxo
        }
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
        print(
            "PassengerRequestManager: Parâmetros de polling ausentes. Cancelando polling.");
        onStatusChanged(
            PassengerStatus.searching, {"error": "Polling parameters missing"});
        timer.cancel();
        return;
      }

      final dynamic statusRespRaw = await PassengerService.requestTravel(
        initialLatitude: _pollingOrigin!.latitude,
        initialLongitude: _pollingOrigin!.longitude,
        finalLatitude: _pollingDestination!.latitude,
        finalLongitude: _pollingDestination!.longitude,
        maxDistance: 5000,
        vehicleCategory: _pollingVehicleCategory!,
      );

      final Map<String, dynamic>? statusResp =
          statusRespRaw is Map<String, dynamic> ? statusRespRaw : null;
      if (statusResp == null) {
        onStatusChanged(PassengerStatus.searching,
            {"error": "Resposta de status inválida"});
        return;
      }

      final Map<String, dynamic>? passengerDataNode =
          statusResp['passenger'] is Map<String, dynamic>
              ? statusResp['passenger'] as Map<String, dynamic>
              : null;

      if (passengerDataNode == null) {
        onStatusChanged(PassengerStatus.searching,
            {"error": "Nó 'passenger' não encontrado na resposta"});
        return;
      }

      // --- LÓGICA DE STATUS ATUALIZADA ---
      // Verifica os status na ordem de prioridade.

      // 1. Viagem em andamento (estado final do polling)
      if (passengerDataNode['in_trip'] == true) {
        timer.cancel();
        onStatusChanged(PassengerStatus.inTrip, statusResp);
        return;
      }

      // 2. Corrida na fila (novo estado)
      if (passengerDataNode['queued'] == true) {
        onStatusChanged(PassengerStatus.queued, statusResp);
        return;
      }

      // 3. Aguardando resposta do motorista
      if (passengerDataNode['waiting_driver_response'] == true) {
        onStatusChanged(PassengerStatus.waitingResponse, statusResp);
        return;
      }

      // 4. Se nenhum dos anteriores, o motorista recusou ou a busca foi reiniciada.
      onStatusChanged(PassengerStatus.searching, statusResp);
      _onDriverRefused?.call();
    });
  }
}