// lib/historyTrips/Ui/screens/travel_help_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart'; // Adicionado para formatação de data/hora
import 'package:provider/provider.dart';
import 'package:syt/chat/Ui/Chat.dart';
import 'package:syt/chat/data/provider/ChatProvider.dart';
import 'package:syt/historyTrips/Ui/widgets/TravelCard.dart'; // Adicionado para usar o TravelCard

class TravelHelpScreen extends StatelessWidget {
  final Map<String, dynamic> travel;
  const TravelHelpScreen({super.key, required this.travel});

  // Função auxiliar para formatar data/hora (semelhante à de TravelHistoryScreen)
  String _formatDateTime(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '';
    try {
      final dt = DateTime.parse(isoDate);
      return DateFormat('dd/MM/yyyy HH:mm').format(dt);
    } catch (e) {
      return isoDate; // Retorna a data original se houver erro no parse
    }
  }

  // Função auxiliar para traduzir status (semelhante à de TravelHistoryScreen)
  String _getDisplayStatus(String? rawStatus) {
    String displayStatus;
    if (rawStatus == null) return "Status desconhecido";
    switch (rawStatus) {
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
        return "Status desconhecido";
    }
    return displayStatus;
  }

  @override
  Widget build(BuildContext context) {
    final travelId =
        travel['travel_id'] as int?; // Adicionado '?' para segurança

    // ⭐ NOVO: calcula expiresAt ou usa fallback de 48 h
    final DateTime expiresAt = travel['chat_expires_at'] != null
        ? DateTime.parse(travel['chat_expires_at'])
        : DateTime.now().add(const Duration(hours: 48));

    // Preparar dados para o TravelCard
    final brand = travel["vehicle_brand"] ?? '';
    final model = travel["vehicle_model"] ?? '';
    final color = travel["vehicle_color"] ?? '';
    final plate = travel["vehicle_license_plate"] ?? '';
    final priceRaw = (travel["travel_price"] ?? '0.0').toString();
    final rawSt = travel["status"] ?? '';
    final start = _formatDateTime(travel["start_date"] as String?);
    final end = _formatDateTime(travel["end_date"] as String?);
    final category = travel["category"] ?? 'Desconhecida';
    final local = travel["local"] ?? '0.0,0.0'; // Coordenadas de fallback
    final driver = travel["driver_name"] ?? '';

    final displayStatus = _getDisplayStatus(rawSt);

    return ChangeNotifierProvider(
      create: (_) =>
          ChatProvider()..init(travelId ?? 0), // Usar travelId com fallback
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Ajuda'),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          // Adicionado para evitar overflow se o card for grande
          child: Column(
            children: [
              // ░░ Header azul “Como podemos ajudar?”
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFF0a488c),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                ),
                child: const Text(
                  'Como podemos ajudar?',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),

              // ░░ Seletor de viagem
              Material(
                elevation: 2,
                child: ListTile(
                  title: const Text(
                    'Selecione outra viagem',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(Icons.keyboard_arrow_down),
                  onTap: () => Navigator.pop(
                      context), // Volta para a tela anterior (TravelHistoryScreen)
                ),
              ),

              // ░░ Botões rápidos
              Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: 24.0,
                    horizontal: 16.0), // Aumentado padding vertical
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: const [
                    _QuickAction(
                      icon: Icons.search,
                      label: 'Perdi um item',
                      onPressed: null, // Defina a ação desejada aqui
                    ),
                    _QuickAction(
                      icon: Icons.report,
                      label: 'Reportar corrida',
                      onPressed: null, // Defina a ação desejada aqui
                    ),
                  ],
                ),
              ),

              // ⭐⭐⭐ CARD DA VIAGEM ADICIONADO AQUI ⭐⭐⭐
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: TravelCard(
                  type: "$brand $model ($color)",
                  dateTime: "Início: $start",
                  endDate: "Fim: $end",
                  destination:
                      "Placa: $plate", // No seu TravelCard, 'destination' é usado para a placa
                  price: priceRaw,
                  status: displayStatus,
                  category: category,
                  local: local, origin: "Motorista: $driver",
                ),
              ),
              // ⭐⭐⭐ FIM DO CARD DA VIAGEM ⭐⭐⭐

              // Espaçamento adicional antes do botão de chat, se necessário
              const SizedBox(
                  height:
                      80), // Ajuste conforme a necessidade para o FAB não sobrepor
            ],
          ),
        ),

        // ░░ Botão flutuante de Chat
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: const Color(0xFF6C63FF),
          icon: const Icon(Icons.chat),
          label: const Text('Chat'),
          onPressed: () {
            if (travelId == null) {
              // Tratar caso onde travelId não está disponível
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
          },
        ),
        floatingActionButtonLocation:
            FloatingActionButtonLocation.endFloat, // Posição do FAB
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FloatingActionButton(
          heroTag: label, // Garante heroTags únicos
          mini: true,
          onPressed: onPressed,
          backgroundColor: const Color(0xFF0a488c),
          child: Icon(icon, color: Colors.white),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
