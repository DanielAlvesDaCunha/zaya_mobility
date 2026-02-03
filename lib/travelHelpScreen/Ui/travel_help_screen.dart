import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/Ui/chat.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';
import 'package:syt/historyTrips/Ui/widgets/travel_card.dart';
import 'package:syt/historyTrips/data/service/history_service.dart';

class TravelHelpScreen extends StatelessWidget {
  final Map<String, dynamic> travel;
  const TravelHelpScreen({super.key, required this.travel});

  String _formatDateTime(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '';
    try {
      final dt = DateTime.parse(isoDate);
      return DateFormat('dd/MM/yyyy HH:mm').format(dt);
    } catch (e) {
      return isoDate;
    }
  }

  String _getDisplayStatus(String? rawStatus) {
    String displayStatus;
    if (rawStatus == null) return "Status desconhecido";
    switch (rawStatus) {
      case "COMPLETED":
        displayStatus = "Viagem finalizada";
        break;
      case "CANCELED_DRIVER":
        displayStatus = "Cancelada pelo motorista";
        break;
      case "CANCELED_PASSENGER":
        displayStatus = "Cancelada pelo passageiro";
        break;
      case "REQUESTED":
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
        return "Status desconhecido";
    }
    return displayStatus;
  }

  @override
  Widget build(BuildContext context) {
    final travelId = travel['travel_id'] as int?;

    final brand = travel["vehicle_brand"] ?? '';
    final model = travel["vehicle_model"] ?? '';
    final color = travel["vehicle_color"] ?? '';
    final plate = travel["vehicle_license_plate"] ?? '';
    final priceRaw = (travel["travel_price"] ?? '0.0').toString();
    final rawSt = travel["status"] ?? '';
    final start = _formatDateTime(travel["start_date"] as String?);
    final end = _formatDateTime(travel["end_date"] as String?);
    final category = travel["category"] ?? 'Desconhecida';
    final local = travel["local"] ?? '0.0,0.0';
    final driver = travel["driver_name"] ?? '';
    final displayStatus = _getDisplayStatus(rawSt);

    void openChat() {
      if (travelId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('ID da viagem não encontrado para iniciar o chat.')),
        );
        return;
      }
      final chatProvider = context.read<ChatProvider>();
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ChangeNotifierProvider.value(
          value: chatProvider,
          child: DraggableScrollableSheet(
            initialChildSize: 0.75,
            minChildSize: 0.75,
            maxChildSize: 0.95,
            expand: false,
            builder: (_, ctrl) => ChatBottomSheet(
              scrollController: ctrl,
              travelId: travelId,
              dragController: DraggableScrollableController(),
            ),
          ),
        ),
      );
    }

    Future<void> fetchTravelDocument() async {
      if (travelId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('ID da viagem não encontrado.')),
        );
        return;
      }

      // Mostra loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      try {
        final document = await HistoryService.getTravelDocument(travelId);

        // Fecha o loading
        if (context.mounted) {
          Navigator.of(context).pop();
        }

        if (document != null) {
          // Sucesso - exibe os dados do documento
          if (context.mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Documento da Viagem'),
                content: SingleChildScrollView(
                  child: Text(document.toString()),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fechar'),
                  ),
                ],
              ),
            );
          }
        } else {
          // Erro ao buscar documento
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Erro ao buscar documento da viagem.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } catch (e) {
        // Fecha o loading
        if (context.mounted) {
          Navigator.of(context).pop();
        }

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }

    // ❌ REMOVIDO: A criação de um novo ChatProvider foi retirada daqui.
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Ajuda'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFF0a488c),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: const Text(
                'Como podemos ajudar?',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
              child: Material(
                elevation: 1,
                borderRadius: BorderRadius.circular(8),
                child: ListTile(
                  title: const Text(
                    'Selecionar outra viagem',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0a488c)),
                  ),
                  trailing: const Icon(Icons.keyboard_arrow_down,
                      color: Color(0xFF0a488c)),
                  onTap: () => Navigator.pop(context),
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 12.0),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: TravelCard(
                type: "$brand $model ($color)",
                dateTime: "Início: $start",
                endDate: "Fim: $end",
                destination: "Placa: $plate",
                price: priceRaw,
                status: displayStatus,
                category: category,
                local: local,
                origin: "Motorista: $driver",
                unreadMessages: 0,
              ),
            ),
            const SizedBox(height: 24.0),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
              child: ElevatedButton.icon(
                icon: const Icon(Icons.chat_bubble_outline_rounded,
                    color: Colors.white),
                label: const Text(
                  'ABRIR CHAT DE AJUDA',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white),
                ),
                onPressed: openChat,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C63FF),
                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  elevation: 3,
                ),
              ),
            ),
            const SizedBox(height: 12.0),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
              child: ElevatedButton.icon(
                icon: const Icon(Icons.receipt_long,
                    color: Colors.white),
                label: const Text(
                  'NOTA FISCAL',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white),
                ),
                onPressed: fetchTravelDocument,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0a488c),
                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  elevation: 3,
                ),
              ),
            ),
            const SizedBox(height: 24.0),
          ],
        ),
      ),
    );
  }
}
