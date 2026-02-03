import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';

class PaymentInfoCard extends StatelessWidget {
  const PaymentInfoCard({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<PayForTravelProvider>(
      builder: (context, payProvider, child) {
        // ⭐ CORREÇÃO AQUI ⭐
        // O card agora só some no estado inicial. Ele permanecerá visível
        // durante a verificação e mesmo após a confirmação.
        if (payProvider.status == CheckoutStatus.initial) {
          return const SizedBox.shrink();
        }

        Widget content;
        Color cardColor = Colors.white;
        Color textColor = Colors.black87;

        // Define o conteúdo e a cor do card com base no estado do provider
        switch (payProvider.status) {
          case CheckoutStatus.loading:
            cardColor = Colors.blueGrey.withOpacity(0.9);
            textColor = Colors.white;
            content = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Text('Verificando...', style: TextStyle(color: textColor)),
              ],
            );
            break;
          case CheckoutStatus.priceDiscovered_InsufficientBalance:
            content = Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Preço Estimado:', style: TextStyle(fontSize: 16)),
                Text(
                  '€${payProvider.estimatedPrice!.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orangeAccent),
                ),
              ],
            );
            break;
          
          // ⭐ MUDANÇA AQUI ⭐
          // Juntamos os dois estados para mostrar a mesma mensagem de sucesso.
          case CheckoutStatus.balanceVerified_ReadyToConfirm:
          case CheckoutStatus.paymentConfirmed:
            content = const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text('Saldo OK. Procurando motorista...'),
              ],
            );
            break;
          case CheckoutStatus.error:
            content = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    payProvider.errorMessage,
                    style: const TextStyle(color: Colors.red),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            );
            break;
          default:
            content = const SizedBox.shrink();
        }

        return Card(
          elevation: 4,
          color: cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
            child: content,
          ),
        );
      },
    );
  }
}
