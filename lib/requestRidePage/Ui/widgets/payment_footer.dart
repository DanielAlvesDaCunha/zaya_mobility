import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/routes_trip_page.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

class PaymentActionFooter extends StatelessWidget {
  final bool areLocationsReady;
  final String selectedCar;
  final VoidCallback onPaymentConfirmed;

  const PaymentActionFooter({
    Key? key,
    required this.areLocationsReady,
    required this.selectedCar,
    required this.onPaymentConfirmed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Consumer<PayForTravelProvider>(
      builder: (context, payProvider, child) {
        Widget infoContent;

        switch (payProvider.status) {
          case CheckoutStatus.loading:
            infoContent = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // VALORES PROPORCIONAIS CORRIGIDOS PARA SEREM VISÍVEIS
                SizedBox(
                  height: size.height * 0.025, // Ex: 2.5% da altura da tela
                  width: size.height * 0.025,  // Usamos a altura para manter o círculo perfeito
                  child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
                SizedBox(width: size.width * 0.04), // Ex: 4% da largura da tela para espaçamento
                const Text('Verificando...', style: TextStyle(color: Colors.white)),
              ],
            );
            break;

          // LÓGICA RESTAURADA PARA MOSTRAR O PREÇO
          case CheckoutStatus.balanceVerified_ReadyToConfirm:
            infoContent = Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Preço Estimado:', style: TextStyle(fontSize: 16)),
                if (payProvider.estimatedPrice != null)
                  Text(
                    '€${payProvider.estimatedPrice!.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF00C853)), // Verde sucesso
                  ),
              ],
            );
            break;

          case CheckoutStatus.priceDiscovered_InsufficientBalance:
            infoContent = Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Preço Estimado:', style: TextStyle(fontSize: 16)),
                if (payProvider.estimatedPrice != null)
                  Text(
                    '€${payProvider.estimatedPrice!.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orangeAccent),
                  ),
              ],
            );
            break;
            
          case CheckoutStatus.error:
            infoContent = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, color: Colors.red, size: 20),
                SizedBox(width: size.width * 0.02), // ESPAÇAMENTO PROPORCIONAL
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
            infoContent = const SizedBox.shrink();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (payProvider.status != CheckoutStatus.initial && payProvider.status != CheckoutStatus.paymentConfirmed)
              Padding(
                padding: EdgeInsets.fromLTRB(size.width * 0.15, 0, size.width * 0.15, 12),
                child: Card(
                  elevation: 4,
                  color: payProvider.status == CheckoutStatus.loading ? Colors.blueGrey.withOpacity(0.8) : Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
                    child: infoContent,
                  ),
                ),
              ),

            SizedBox(
              width: size.width * 0.7,
              child: GradientButton(
                text: payProvider.buttonText,
                onPressed: (areLocationsReady && payProvider.status != CheckoutStatus.loading)
                    ? () async {
                        final rideProvider = Provider.of<RideProvider>(context, listen: false);
                        
                        await payProvider.handlePaymentAction(
                          origin: rideProvider.originPosition!,
                          destination: rideProvider.destinationPosition!,
                          vehicleCategory: selectedCar,
                          context: context,
                        );

                        if (payProvider.status == CheckoutStatus.paymentConfirmed && context.mounted) {
                          onPaymentConfirmed();
                        } else if (payProvider.status == CheckoutStatus.error && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text("Erro: ${payProvider.errorMessage}")),
                          );
                        }
                      }
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }
}