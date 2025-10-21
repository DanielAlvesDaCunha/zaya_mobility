// lib/tripPage/Ui/cancel_ride_dialog.dart
import 'package:flutter/material.dart';

class CancelRideDialog {
  /// Exibe o pop-up e devolve `true` se o usuário confirmar.
  ///
  /// * [createdAt] – instante em que a `TripPage` foi aberta
  /// * [feeAfter]  – duração em minutos após a qual passa a existir taxa (padrão: 4 minutos)
  static Future<bool> show({
    required BuildContext context,
    required DateTime createdAt,
    int feeAfter = 4,
  }) async {
    final int minutesSinceRequest = DateTime.now().difference(createdAt).inMinutes;

    // Regra a: Até 4 minutos - sem custos
    // Regra b: Após 4 minutos - tarifa mínima
    final bool chargeFee = minutesSinceRequest >= feeAfter;

    final String content = chargeFee
        ? 'A solicitação tem mais de $feeAfter minutos.\n'
            'Ao cancelar agora será cobrada a tarifa mínima para '
            'compensar o motorista.\n\nDeseja continuar?'
        : 'Tem certeza de que deseja cancelar a corrida?\n\n'
            'O cancelamento é gratuito nos primeiros $feeAfter minutos.';

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancelar corrida'),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              chargeFee ? 'Cancelar com taxa' : 'Sim',
              style: const TextStyle(color: Color(0xFFc62828)),
            ),
          ),
        ],
      ),
    );

    return result ?? false;
  }
}
