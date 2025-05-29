import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:geocoding/geocoding.dart';

class TravelCard extends StatelessWidget {
  final String type;
  final String dateTime;
  final String origin;
  final String destination;
  final String price; // ex.: "3.82"
  final String status; // ex.: "Viagem finalizada"
  final String endDate;
  final String category; // ex.: "SytPlus"
  final String local; // "lat,lon"

  const TravelCard({
    Key? key,
    required this.type,
    required this.dateTime,
    required this.origin,
    required this.destination,
    required this.price,
    required this.status,
    required this.endDate,
    required this.category,
    required this.local,
  }) : super(key: key);

  // ---------- MAPAS DE CORES ----------

  /// Cor do bullet de acordo com a categoria do carro.
  static final Map<String, Color> _statusColors = {
    // Alterado para não ser const para facilitar a leitura dinâmica se necessário, mas estático ainda é bom
    'viagem finalizada': Colors.green,
    // NOVAS CHAVES E CORES PARA CANCELAMENTO
    'cancelada pelo motorista': Colors.red.shade700,
    'cancelada pelo passageiro': Colors.red.shade400,
    'viagem requisitada':
        Colors.amber, // Já existia, corresponde a REQUESTED agora
    'viagem aceita': Colors.indigo,
    'viagem em progresso': Colors.blue,
    'viagem recusada': Colors
        .orange.shade700, // Alterada de Colors.grey para algo mais distinto
    // Chave para o status desconhecido se você quiser uma cor específica para ele também
    // 'status desconhecido': Colors.black54,
  };
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wGap = size.width * 0.02;
    final hGap = size.height * 0.015;

    // Formata preço em euro (pt_PT).
    final currency = NumberFormat.simpleCurrency(locale: 'pt_PT');
    final parsed = double.tryParse(price.replaceAll(',', '.')) ?? 0.0;
    final formattedPrice = currency.format(parsed);

    // Seleção de cores.
    final bulletColor = _statusColors [category] ?? Colors.orange;
    final statusColor = _statusColors[status.toLowerCase()] ?? Colors.grey;

    // Converte coordenadas para endereço.
    final parts = local.split(',');
    final lat = double.tryParse(parts[0]) ?? 0.0;
    final lon = double.tryParse(parts[1]) ?? 0.0;

    return Container(
      margin: EdgeInsets.only(bottom: hGap),
      padding: EdgeInsets.all(hGap),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---------- Linha superior ----------
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: bulletColor,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: wGap),
              Expanded(
                child: Row(
                  children: [
                    // 1) Categoria (SytPlus, SytComf …) em destaque
                    Expanded(
                      child: Text(
                        category,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: wGap),
                    // 2) Dados do carro (marca modelo cor) no cantinho
                    Text(
                      type,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          SizedBox(height: hGap),

          // ---------- Início + Valor ----------
          Row(
            children: [
              const Icon(Icons.access_time, size: 16, color: Colors.grey),
              SizedBox(width: wGap / 2),
              Expanded(
                child: Text(
                  dateTime,
                  style: const TextStyle(color: Colors.grey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: wGap),
              Text(
                'Valor: $formattedPrice',
                style: const TextStyle(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),

          SizedBox(height: hGap / 2),

          // ---------- Fim + Status ----------
          Row(
            children: [
              const Icon(Icons.flag, size: 16, color: Colors.grey),
              SizedBox(width: wGap / 2),
              Expanded(
                child: Text(
                  endDate,
                  style: const TextStyle(color: Colors.grey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: wGap),
              Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),

          SizedBox(height: hGap),

          // ---------- Origem ----------
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: wGap),
              Expanded(
                child: Text(
                  origin,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          SizedBox(height: hGap / 2),

          // ---------- Destino ----------
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Colors.orange,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: wGap),
              Expanded(
                child: Text(
                  destination,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          SizedBox(height: hGap / 2),

          // ---------- Endereço convertido ----------
          FutureBuilder<List<Placemark>>(
            future: placemarkFromCoordinates(lat, lon),
            builder: (ctx, snap) {
              final address = (snap.hasData && snap.data!.isNotEmpty)
                  ? '${snap.data![0].street}, ${snap.data![0].locality}'
                  : local;

              return Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                  SizedBox(width: wGap / 2),
                  Expanded(
                    child: Text(
                      address,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
