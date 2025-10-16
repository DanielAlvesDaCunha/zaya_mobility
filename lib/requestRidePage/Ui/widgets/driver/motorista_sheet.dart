import 'dart:async';
import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/icon/photo_aws_manager.dart';
import 'package:syt/requestRidePage/Ui/popUp/PopUpSaldo.dart';
import 'package:syt/requestRidePage/data/provider/funcs/insertPassenger/passenger_request_manager.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/logic_ride.dart';
import 'package:syt/universalWidgets/GradientButtonLess.dart';

typedef DriverRefusedCallback = void Function();
typedef TripAcceptedCallback = void Function(Map<String, dynamic> resp);

class MotoristasProximosSheet extends StatefulWidget {
  const MotoristasProximosSheet({
    super.key,
    required this.drivers,
    required this.logic,
    required this.prm,
    required this.selectedCar,
    required this.passengerName,
    required this.onTripAccepted,
    required this.onDriverRefused,
    required this.onDisconnectRide,
    required this.sessionId,
    this.estimatedPrice,
  });

  final List<Map<String, dynamic>> drivers;
  final RideRequestLogic logic;
  final PassengerRequestManager prm;
  final String selectedCar;
  final String passengerName;
  final TripAcceptedCallback onTripAccepted;
  final DriverRefusedCallback onDriverRefused;
  final Future<void> Function() onDisconnectRide;
  final int sessionId;
  final double? estimatedPrice;

  static Future<String?> show(
    BuildContext context, {
    required List<Map<String, dynamic>> drivers,
    required RideRequestLogic logic,
    required PassengerRequestManager prm,
    required String selectedCar,
    required String passengerName,
    required TripAcceptedCallback onTripAccepted,
    required DriverRefusedCallback onDriverRefused,
    required Future<void> Function() onDisconnectRide,
    required int sessionId,
    double? estimatedPrice,
  }) async {
    // A lógica para evitar múltiplas aberturas agora é de responsabilidade
    // da tela que chama este método (RideRequestPage já faz isso com a flag `_isBottomSheetOpen`).
    final String? result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => MotoristasProximosSheet(
        // A GlobalKey estática foi removida para corrigir o erro.
        drivers: drivers,
        logic: logic,
        prm: prm,
        selectedCar: selectedCar,
        passengerName: passengerName,
        onTripAccepted: onTripAccepted,
        onDriverRefused: onDriverRefused,
        onDisconnectRide: onDisconnectRide,
        sessionId: sessionId,
        estimatedPrice: estimatedPrice,
      ),
    );

    return result;
  }

  @override
  _MotoristasProximosSheetState createState() =>
      _MotoristasProximosSheetState();
}

class _MotoristasProximosSheetState extends State<MotoristasProximosSheet> {
  bool _isChoosing = false;
  int? _currentlySelectedDriverId;
  List<Map<String, dynamic>> _allDriversMasterList = [];
  List<Map<String, dynamic>> _visibleDrivers = [];
  final Map<int, DateTime> _blockedUntil = {};
  int? _driverDisplayingRefusalStateId;
  Timer? _refusalDisplayTimer;
  ImageProvider? avatar;

  @override
  void initState() {
    super.initState();
    _allDriversMasterList = List.from(widget.drivers);
    _refreshVisibleDrivers();
    // Carrega o avatar uma vez. (Não precisa estar aqui se a foto for por motorista)
    // Se cada motorista tem sua foto, a lógica no `FutureBuilder` já é suficiente.
  }

  @override
  void didUpdateWidget(MotoristasProximosSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sessionId != oldWidget.sessionId) {
      setState(() {
        _isChoosing = false;
        _currentlySelectedDriverId = null;
        _driverDisplayingRefusalStateId = null;
        _refusalDisplayTimer?.cancel();
      });
      _updateAndRefreshDriversList(widget.drivers);
    }
  }

  @override
  void dispose() {
    _refusalDisplayTimer?.cancel();
    super.dispose();
  }

  void _updateAndRefreshDriversList(List<Map<String, dynamic>> newList) {
    if (!mounted) return;
    setState(() {
      _allDriversMasterList = List.from(newList);
      _refreshVisibleDrivers();
    });
  }

  void _refreshVisibleDrivers() {
    final now = DateTime.now();
    if (!mounted) return;
    setState(() {
      _visibleDrivers = _allDriversMasterList.where((d) {
        final id = d['driver_id'] as int;
        final until = _blockedUntil[id];
        return until == null || until.isBefore(now);
      }).toList();
    });
  }

  void _blockDriverTemporarily(int driverId, {Duration duration = const Duration(seconds: 10)}) {
    _blockedUntil[driverId] = DateTime.now().add(duration);
    _refreshVisibleDrivers();
    Timer(duration, () {
      if (!mounted) return;
      _blockedUntil.remove(driverId);
      _refreshVisibleDrivers();
    });
  }

  Future<void> _handleSelect(int driverId) async {
    if (_isChoosing || _driverDisplayingRefusalStateId != null) return;
    _refusalDisplayTimer?.cancel();

    final origin = widget.logic.originPosition;
    final destination = widget.logic.destinationPosition;
    if (origin == null || destination == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Origem ou destino não definidos.')));
      }
      return;
    }

    setState(() {
      _isChoosing = true;
      _currentlySelectedDriverId = driverId;
      _driverDisplayingRefusalStateId = null;
    });

    widget.prm.confirmDriver(
      driverId: driverId,
      passengerName: widget.passengerName,
      origin: origin,
      destination: destination,
      vehicleCategory: widget.selectedCar,
      onStatusChanged: (status, resp) {
        if (!mounted) return;
        switch (status) {
          case PassengerStatus.waitingResponse:
            break;
          case PassengerStatus.queued:
          case PassengerStatus.inTrip:
            _refusalDisplayTimer?.cancel();
            widget.onTripAccepted(resp);
            break;
          case PassengerStatus.searching:
            if (resp['passenger']?['available_drivers'] != null) {
              final newDrivers = (resp['passenger']['available_drivers'] as List)
                  .cast<Map<String, dynamic>>();
              _updateAndRefreshDriversList(newDrivers);
            }

            final int? refusedDriverIdFromSelection = _currentlySelectedDriverId;
            _refusalDisplayTimer?.cancel();
            setState(() {
              _isChoosing = false;
              _currentlySelectedDriverId = null;
              if (refusedDriverIdFromSelection != null) {
                _driverDisplayingRefusalStateId = refusedDriverIdFromSelection;
              }
            });
            if (refusedDriverIdFromSelection != null) {
              _refusalDisplayTimer = Timer(const Duration(seconds: 1), () {
                if (!mounted) return;
                bool needsToBlock = false;
                if (_driverDisplayingRefusalStateId == refusedDriverIdFromSelection) {
                  setState(() => _driverDisplayingRefusalStateId = null);
                  needsToBlock = true;
                } else {
                  needsToBlock = true;
                }
                if (needsToBlock) {
                  _blockDriverTemporarily(refusedDriverIdFromSelection,
                      duration: const Duration(seconds: 20));
                }
                if (_visibleDrivers.isEmpty) {
                  widget.onDriverRefused();
                }
              });
            } else {
              if (_visibleDrivers.isEmpty) {
                widget.onDriverRefused();
              }
            }
            break;
          case PassengerStatus.driversFound:
            break;
        }
      },
      onError: (error) async {
        if (!mounted) return;
        _refusalDisplayTimer?.cancel();
        debugPrint(
            "Erro ao confirmar motorista (ID: $_currentlySelectedDriverId): $error");
        setState(() {
          _isChoosing = false;
          _currentlySelectedDriverId = null;
          _driverDisplayingRefusalStateId = null;
        });
        await widget.onDisconnectRide();
        widget.prm.dispose();
        if (mounted) {
          await _showSaldoPopup(context);
        }
      },
    );
  }

  bool _isSaldoPopupOpen = false;
  Future<void> _showSaldoPopup(BuildContext ctx) async {
    if (_isSaldoPopupOpen || !mounted) return;
    _isSaldoPopupOpen = true;

    await PopupHelper.showPaymentAlert(
      context: context,
      title: 'Atenção',
      message: 'Sem saldo suficiente para solicitar a corrida.',
      onGoToPayment: () => Navigator.of(ctx, rootNavigator: true).pop(),
      onCancel: () => Navigator.of(ctx, rootNavigator: true).pop(),
    );

    if (mounted) _isSaldoPopupOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .4,
      minChildSize: .2,
      maxChildSize: .8,
      builder: (_, scrollController) {
        Widget sheetContent;
        if (_allDriversMasterList.isEmpty && !_isChoosing && _driverDisplayingRefusalStateId == null) {
          sheetContent = Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text("A procurar motoristas próximos...", textAlign: TextAlign.center, style: TextStyle(fontSize: 16.0, color: Colors.grey.shade700)),
              ],
            ),
          );
        } else if (_visibleDrivers.isEmpty && !_isChoosing && _driverDisplayingRefusalStateId == null) {
          sheetContent = Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(20.0),
            child: Text("Nenhum motorista disponível no momento.\nAguarde ou tente novamente mais tarde.", textAlign: TextAlign.center, style: TextStyle(fontSize: 16.0, color: Colors.grey.shade700)),
          );
        } else {
          sheetContent = ListView.builder(
            controller: scrollController,
            itemCount: _visibleDrivers.length,
            itemBuilder: (_, i) {
              final d = _visibleDrivers[i];
              final driverId = d['driver_id'] as int;
              final distanceValue = (d['distance'] as num?) ?? 0;
              final travelPriceValue = (d['travel_price'] as num?) ?? 0;
              final dist = distanceValue / 1000;
              final bool isThisDriverSelectedForLoading = _currentlySelectedDriverId == driverId && _isChoosing;
              final bool isThisDriverDisplayingRefusal = _driverDisplayingRefusalStateId == driverId;
              final bool isOnAnotherTrip = d['is_on_another_trip'] ?? false;

              // Calcula o cashback se o preço estimado for maior que o preço do motorista
              double? cashbackValue;
              if (widget.estimatedPrice != null && travelPriceValue > 0) {
                final difference = widget.estimatedPrice! - travelPriceValue;
                if (difference > 0) {
                  cashbackValue = difference;
                }
              }

              Widget trailingWidget;
              if (isThisDriverSelectedForLoading) {
                trailingWidget = const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    SizedBox(height: 4),
                    Text("A aguardar...", style: TextStyle(fontSize: 10)),
                  ]),
                );
              } else if (isThisDriverDisplayingRefusal) {
                trailingWidget = const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.close, color: Colors.red, size: 24),
                    SizedBox(height: 4),
                    Text("Recusado", style: TextStyle(fontSize: 10, color: Colors.red)),
                  ]),
                );
              } else {
                trailingWidget = GradientButtonLess(
                  text: 'Selecionar',
                  onPressed: (_isChoosing || _driverDisplayingRefusalStateId != null) ? null : () => _handleSelect(driverId),
                );
              }
              return ListTile(
                leading: FutureBuilder<ImageProvider?>(
                  future: UserPhotoService.getUserPhotoProviderByUrl(d['driver_photo']),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.done &&
                        !snapshot.hasError &&
                        snapshot.data != null) {
                      return Container(
                        width: size.width * 0.15,
                        height: size.width * 0.15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey.shade200,
                          image: DecorationImage(
                            fit: BoxFit.cover,
                            image: snapshot.data!,
                          ),
                        ),
                      );
                    }
                    return CircleAvatar(
                      radius: size.width * 0.075,
                      backgroundColor: Colors.blueGrey,
                      child: Icon(Icons.person,
                          size: size.width * 0.08, color: Colors.white),
                    );
                  },
                ),
                title: Text(d['driver_name'] ?? 'Motorista desconhecido',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Distância: ${dist.toStringAsFixed(1)} km'),
                      Text('Preço: € ${travelPriceValue.toStringAsFixed(2)}'),
                      if (cashbackValue != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            '🎉 Cashback: € ${cashbackValue.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF00C853), // Verde sucesso
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      Text(
                          'Veículo: ${d['vehicle']?['license_plate'] ?? 'N/A'} — ${d['vehicle']?['model'] ?? ''} (${d['vehicle']?['color'] ?? ''})'),
                      if (isOnAnotherTrip)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            'Motorista a finalizar uma viagem. Entrará na fila.',
                            style: TextStyle(
                                fontSize: 12,
                                color: Colors.blue.shade800,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                    ]),
                trailing: SizedBox(
                    width: size.width * .25,
                    height: size.height * .05,
                    child: Center(child: trailingWidget)),
              );
            },
          );
        }
        return sheetContent;
      },
    );
  }
}