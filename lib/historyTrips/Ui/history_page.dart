import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syt/historyTrips/Ui/widgets/travel_card.dart';
import 'package:syt/historyTrips/data/service/history_service.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/travelHelpScreen/Ui/travel_help_screen.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({Key? key}) : super(key: key);

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late Future<List<dynamic>?> _futureHistory;

  @override
  void initState() {
    super.initState();
    _futureHistory = HistoryService.getTravelHistory();
  }

  String _formatDateTime(String isoDate) {
    if (isoDate.isEmpty) return '';
    final dt = DateTime.parse(isoDate);
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
   final unreadMessagesProvider = Provider.of<PassengerUnreadMessagesProvider>(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Corridas'),
        centerTitle: true,
      ),
      body: FutureBuilder<List<dynamic>?>(
        future: _futureHistory,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snap.hasError) {
            return Center(child: Text('Erro: ${snap.error}'));
          } else if (snap.data == null || snap.data!.isEmpty) {
            return const Center(child: Text('Nenhum histórico encontrado.'));
          }

          // ----------- NOVO: ordena por start_date (mais recente primeiro) -----------
          final List<Map<String, dynamic>> history =
              List<Map<String, dynamic>>.from(snap.data!)
                ..sort((a, b) {
                  final aDate = DateTime.tryParse(a['start_date'] ?? '') ??
                      DateTime.fromMillisecondsSinceEpoch(0);
                  final bDate = DateTime.tryParse(b['start_date'] ?? '') ??
                      DateTime.fromMillisecondsSinceEpoch(0);
                  return bDate.compareTo(aDate); // descrescente
                });
          // --------------------------------------------------------------------------
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: history.length,
            itemBuilder: (ctx, i) {
              final item = history[i];
              final travelId = item['travel_id'] as int? ?? 0;

        

               final int unreadCountForThisTravel =
                  unreadMessagesProvider.getUnreadCountForTravel(travelId);
              final brand = item["vehicle_brand"] ?? '';
              final model = item["vehicle_model"] ?? '';
              final color = item["vehicle_color"] ?? '';
              final plate = item["vehicle_license_plate"] ?? '';
              final priceRaw = item["travel_price"] ?? '';
              final rawSt = item["status"] ?? '';
              final start = _formatDateTime(item["start_date"] ?? '');
              final end = _formatDateTime(item["end_date"] ?? '');
              final driver = item["driver_name"] ?? '';
              final category = item["category"] ?? '';
              final local = item["local"] ?? '';

              // status amigável + cor
              String displayStatus;
              switch (rawSt) {
                case "COMPLETED":
                  displayStatus = "Viagem finalizada";
                  break;
                // CASOS DE CANCELAMENTO ATUALIZADOS
                case "CANCELED_DRIVER":
                  displayStatus = "Cancelada pelo motorista";
                  break;
                case "CANCELED_PASSENGER":
                  displayStatus = "Cancelada pelo passageiro";
                  break;
                // CASO DE REQUISIÇÃO ATUALIZADO
                case "REQUESTED": // Anteriormente "REQUEST"
                  displayStatus = "Viagem requisitada";
                  break;
                case "ACCEPTED":
                  displayStatus = "Viagem aceita";
                  break;
                case "IN_PROGRESS":
                  displayStatus = "Viagem em progresso";
                  break;
                case "REFUSED":
                  displayStatus = "Viagem recusada";
                  break;
                default:
                  displayStatus =
                      "Status: ${rawSt.isNotEmpty ? rawSt : 'desconhecido'}"; // Mostrar o status raw se for desconhecido
              }

              return InkWell(
                // 👈 ADICIONAR
                onTap: () {
                  if (travelId != 0) {
                    // Apenas se tiver um travelId válido
                    Provider.of<PassengerUnreadMessagesProvider>(context, listen: false)
                        .clearUnreadCount(travelId);

                    // Opcional: Cancelar a notificação do sistema para esta viagem
                    // Lembre-se de ter acesso ao seu NotificationService aqui
                    // NotificationService.cancelNotification(travelId);
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TravelHelpScreen(travel: item),
                    ),
                  );
                },

                child: TravelCard(
                  type: "$brand $model ($color)",
                  dateTime: "Início: $start",
                  endDate: "Fim: $end",
                  origin: "Motorista: $driver",
                  destination: "Placa: $plate",
                  price: priceRaw, // passa só "3.82"
                  status: displayStatus,
                  category: category,
                  local: local,
                  unreadMessages: unreadCountForThisTravel,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
