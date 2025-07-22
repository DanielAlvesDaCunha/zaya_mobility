// lib/historyTrips/Ui/screens/travel_help_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/Ui/chat.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';
import 'package:syt/historyTrips/Ui/widgets/travel_card.dart';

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
              content: Text(
                  'ID da viagem não encontrado para iniciar o chat.')),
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

    return ChangeNotifierProvider(
      create: (_) => ChatProvider()..init(travelId ?? 0),
      child: Scaffold(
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
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0), // Adicionado um pouco de padding vertical
                child: Material(
                  elevation: 1,
                  borderRadius: BorderRadius.circular(8),
                  child: ListTile(
                    title: const Text(
                      //  Texto alterado para maior clareza da ação:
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
              const SizedBox(height: 12.0), // Ajuste fino no espaçamento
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
                  origin: "Motorista: $driver", unreadMessages: 0, // Adicionei um valor fixo para unreadMessages
                ),
              ),
              const SizedBox(height: 24.0),
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20.0, vertical: 16.0),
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
              const SizedBox(height: 24.0),
            ],
          ),
        ),
      ),
    );
  }
}