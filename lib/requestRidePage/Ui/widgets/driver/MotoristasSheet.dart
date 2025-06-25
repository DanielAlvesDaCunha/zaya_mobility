import 'dart:async';
import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/icon/photo_aws_manager.dart';
import 'package:syt/requestRidePage/Ui/popUp/PopUpSaldo.dart';
import 'package:syt/requestRidePage/data/provider/funcs/insertPassenger/PassengerRequestManager.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/LogicRide.dart';
import 'package:syt/universalWidgets/GradientButtonLess.dart';

typedef DriverRefusedCallback = void Function();
typedef TripAcceptedCallback = void Function(Map<String, dynamic> resp);
typedef DialogActionCallback = void Function(BuildContext dialogCtx);

class MotoristasProximosSheet extends StatefulWidget {
  const MotoristasProximosSheet({
    super.key,
    required this.drivers,
    required this.logic,
    required this.prm,
    required this.selectedCar,
    required this.onTripAccepted,
    required this.onDriverRefused,
    required this.onDisconnectRide,
  });

  final List<Map<String, dynamic>> drivers;
  final RideRequestLogic logic;
  final PassengerRequestManager prm;
  final String selectedCar;
  final TripAcceptedCallback onTripAccepted;
  final DriverRefusedCallback onDriverRefused;
  final Future<void> Function() onDisconnectRide;

  static bool _isSheetOpen = false;
  static final _sheetKey = GlobalKey<_MotoristasProximosSheetState>();
  static bool isCurrentlyOpen() => _isSheetOpen;

  static Future<String?> show(
    BuildContext context, {
    required List<Map<String, dynamic>> drivers,
    required RideRequestLogic logic,
    required PassengerRequestManager prm,
    required String selectedCar,
    required TripAcceptedCallback onTripAccepted,
    required DriverRefusedCallback onDriverRefused,
    required Future<void> Function() onDisconnectRide,
  }) async {
    if (_isSheetOpen) return null; // já há uma aberta
    _isSheetOpen = true;

    final String? result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      isDismissible: false, // tap fora NÃO fecha
      enableDrag: true, // arrastar ↓ fecha
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => MotoristasProximosSheet(
        key: _sheetKey,
        drivers: drivers,
        logic: logic,
        prm: prm,
        selectedCar: selectedCar,
        onTripAccepted: onTripAccepted,
        onDriverRefused: onDriverRefused,
        onDisconnectRide: onDisconnectRide,
      ),
    );

    _isSheetOpen = false;
    return result; // 'internal' ou null
  }

  static void updateDrivers(List<Map<String, dynamic>> list) {
    _sheetKey.currentState?._updateAndRefreshDriversList(list);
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
    UserPhotoService.getUserPhotoProvider().then((img) {
      if (img != null && mounted) {
        setState(() => avatar = img);
      }
    });
  }

  @override
  void dispose() {
    _refusalDisplayTimer?.cancel();
    super.dispose();
  }

  void _updateAndRefreshDriversList(List<Map<String, dynamic>> newList) {
    if (!mounted) return;
    _allDriversMasterList = List.from(newList);
    _refreshVisibleDrivers();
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

  // Função de bloqueio agora aceita a duração como parâmetro obrigatório
  // para clareza, ou mantemos o default e passamos explicitamente.
  // Vamos manter o default e passar explicitamente para esta chamada específica.
  void _blockDriverTemporarily(int driverId,
      {Duration duration = const Duration(seconds: 10)}) {
    // Default continua 10s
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

    // 🔄 NEW ─────────────  proteção contra null
    final origin = widget.logic.originPosition;
    final destination = widget.logic.destinationPosition;
    if (origin == null || destination == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Origem ou destino não definidos.')));
      }
      return; // sai cedo, evita exceção
    }
    // ───────────────────────────────────────────

    setState(() {
      _isChoosing = true;
      _currentlySelectedDriverId = driverId;
      _driverDisplayingRefusalStateId = null;
    });

    widget.prm.confirmDriver(
      driverId: driverId,
      origin: origin, // já seguros
      destination: destination,
      vehicleCategory: widget.selectedCar,
      onStatusChanged: (status, resp) {
        if (!mounted) return;
        switch (status) {
          case PassengerStatus.waitingResponse:
            break;
          case PassengerStatus.inTrip:
            _refusalDisplayTimer?.cancel();
            setState(() {
              _isChoosing = false;
              _currentlySelectedDriverId = null;
              _driverDisplayingRefusalStateId = null;
            });
            if (Navigator.canPop(context)) {
              Navigator.of(context).pop();
            }
            widget.onTripAccepted(resp);
            break;
          case PassengerStatus.searching:
            final int? refusedDriverIdFromSelection =
                _currentlySelectedDriverId;
            _refusalDisplayTimer?.cancel();

            setState(() {
              _isChoosing = false;
              _currentlySelectedDriverId = null;
              if (refusedDriverIdFromSelection != null) {
                _driverDisplayingRefusalStateId = refusedDriverIdFromSelection;
              }
            });

            if (refusedDriverIdFromSelection != null) {
              // **AJUSTE 1: Mostrar "Recusado" por 1 segundo**
              _refusalDisplayTimer = Timer(const Duration(seconds: 1), () {
                if (!mounted) return;
                bool needsToBlock = false;
                if (_driverDisplayingRefusalStateId ==
                    refusedDriverIdFromSelection) {
                  setState(() {
                    _driverDisplayingRefusalStateId = null;
                  });
                  needsToBlock = true;
                } else {

                  needsToBlock = true;
                }

                if (needsToBlock) {
                  // **AJUSTE 2: Bloquear por 20 segundos**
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
        print(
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
        if (_allDriversMasterList.isEmpty &&
            !_isChoosing &&
            _driverDisplayingRefusalStateId == null) {
          sheetContent = Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  "Procurando motoristas próximos...",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16.0, color: Colors.grey.shade700),
                ),
              ],
            ),
          );
        } else if (_visibleDrivers.isEmpty &&
            !_isChoosing &&
            _driverDisplayingRefusalStateId == null) {
          sheetContent = Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(20.0),
            child: Text(
              "Nenhum motorista disponível no momento.\nAguarde ou tente novamente mais tarde.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.0, color: Colors.grey.shade700),
            ),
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
              final bool isThisDriverSelectedForLoading =
                  _currentlySelectedDriverId == driverId && _isChoosing;
              final bool isThisDriverDisplayingRefusal =
                  _driverDisplayingRefusalStateId == driverId;

              Widget trailingWidget;
              if (isThisDriverSelectedForLoading) {
                trailingWidget = const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5)),
                    SizedBox(height: 4),
                    Text("Aguardando...", style: TextStyle(fontSize: 10)),
                  ]),
                );
              } else if (isThisDriverDisplayingRefusal) {
                trailingWidget = const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.close, color: Colors.red, size: 24),
                    SizedBox(height: 4),
                    Text("Recusado",
                        style: TextStyle(fontSize: 10, color: Colors.red)),
                  ]),
                );
              } else {
                trailingWidget = GradientButtonLess(
                  text: 'Selecionar',
                  onPressed:
                      (_isChoosing || _driverDisplayingRefusalStateId != null)
                          ? null
                          : () => _handleSelect(driverId),
                );
              }
              return ListTile(
                leading: FutureBuilder<ImageProvider?>(
                  future: UserPhotoService.getUserPhotoProviderByUrl(
                      d['driver_photo']),
                  builder: (context, snapshot) {
                    final driverPhoto = snapshot.data;
                    return CircleAvatar(
                        backgroundColor: const Color.fromARGB(0, 0, 0, 0),
                        child: CircleAvatar(
                          backgroundColor: const Color.fromARGB(
                              0, 96, 125, 139), // cor de fundo visível
                          radius: size.width * 0.12,
                          backgroundImage: driverPhoto,
                          child: driverPhoto == null
                              ? Icon(Icons.person,
                                  size: size.width * 0.12,
                                  color: Colors.white) // branco sobre azul
                              : null,
                        ));
                  },
                ),
                title: Text(d['driver_name'] ?? 'Motorista desconhecido',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Distância: ${dist.toStringAsFixed(1)} km'),
                      Text('Preço: € ${travelPriceValue.toStringAsFixed(2)}'),
                      Text(
                          'Veículo: ${d['vehicle']?['license_plate'] ?? 'N/A'} — ${d['vehicle']?['model'] ?? ''} (${d['vehicle']?['color'] ?? ''})'),
                    ]),
                trailing: SizedBox(
                    width: size.width * .3,
                    height: size.height * .06,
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
