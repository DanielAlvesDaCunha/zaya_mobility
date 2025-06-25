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
  final int unreadMessages; // contador de mensagens não-lidas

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
    required this.unreadMessages,
  }) : super(key: key);

  /*───────────────── mapa de cores ─────────────────*/
  static final Map<String, Color> _statusColors = {
    'viagem finalizada': Colors.green,
    'cancelada pelo motorista': Colors.red.shade700,
    'cancelada pelo passageiro': Colors.red.shade400,
    'viagem requisitada': Colors.amber,
    'viagem aceita': Colors.indigo,
    'viagem em progresso': Colors.blue,
    'viagem recusada': Colors.orange.shade700,
  };
  static const Map<String, Color> _categoryColors = {
    'SytMob': Colors.lightBlue,
    'SytComf': Colors.blue,
    'SytPlus': Colors.purple,
    'SytGreen': Colors.green,
    'SytLux': Color.fromARGB(255, 91, 76, 175),
  };

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wGap = size.width * 0.02;
    final hGap = size.height * 0.015;

    /*──────────── formatação de preço ────────────*/
    final currency = NumberFormat.simpleCurrency(locale: 'pt_PT');
    final parsedPrice = double.tryParse(price.replaceAll(',', '.')) ?? 0.0;
    final formattedPrice = currency.format(parsedPrice);

    /*──────────── seleção de cores ───────────────*/
    final bulletColor = _categoryColors[category] ?? Colors.orange;
    final statusColor = _statusColors[status.toLowerCase()] ?? Colors.grey;

    /*──────────── endereço a partir de lat/lon ───*/
    final parts = local.split(',');
    final lat = double.tryParse(parts[0]) ?? 0.0;
    final lon = double.tryParse(parts[1]) ?? 0.0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        /*────────── Cartão ─────────────────────────*/
        Container(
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
              /*──────── linha superior ────────*/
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

              /*──────── início + valor ─────────*/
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

              /*──────── fim + status ───────────*/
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

              /*──────── origem ─────────────────*/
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

              /*──────── destino ────────────────*/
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

              /*──────── endereço convertido ────*/
              FutureBuilder<List<Placemark>>(
                future: placemarkFromCoordinates(lat, lon),
                builder: (ctx, snap) {
                  final address = (snap.hasData && snap.data!.isNotEmpty)
                      ? '${snap.data![0].street}, ${snap.data![0].locality}'
                      : local;

                  return Row(
                    children: [
                      const Icon(Icons.location_on,
                          size: 16, color: Colors.grey),
                      SizedBox(width: wGap / 2),
                      Expanded(
                        child: Text(
                          address,
                          style:
                              const TextStyle(fontSize: 12, color: Colors.grey),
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
        ),

        /*──────── badge de não-lidas ─────────*/
        if (unreadMessages > 0)
          Positioned(
            top: -6,
            right: -6,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              alignment: Alignment.center,
              child: Text(
                unreadMessages > 99 ? '99+' : '$unreadMessages',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
