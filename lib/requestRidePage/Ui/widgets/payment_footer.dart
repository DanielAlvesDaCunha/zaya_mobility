import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/requestRidePage/data/provider/funcs/RideProvider.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/RoutesTripPage.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

/// Um widget que gerencia e exibe a UI para o fluxo de pagamento.
///
/// Inclui um card de informações (preço, status) e o botão de ação principal,
/// mantendo a tela principal (`RideRequestPage`) limpa e focada em outras lógicas.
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

    // Usamos um Consumer para reagir às mudanças do PayForTravelProvider
    return Consumer<PayForTravelProvider>(
      builder: (context, payProvider, child) {
        Widget infoContent;

        // Define o conteúdo do card de informações com base no estado do provider
        switch (payProvider.status) {
          case CheckoutStatus.loading:
            infoContent = const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
                SizedBox(width: 16),
                Text('Verificando...', style: TextStyle(color: Colors.white)),
              ],
            );
            break;
          case CheckoutStatus.priceDiscovered_InsufficientBalance:
            infoContent = Row(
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
          case CheckoutStatus.balanceVerified_ReadyToConfirm:
            infoContent = const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text('Saldo verificado. Pronto para confirmar.'),
              ],
            );
            break;
          case CheckoutStatus.error:
            infoContent = Row(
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
            infoContent = const SizedBox.shrink();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Seção do Card de Informações
            // Só aparece se houver um status relevante (não inicial ou já confirmado)
            if (payProvider.status != CheckoutStatus.initial && payProvider.status != CheckoutStatus.paymentConfirmed)
              Padding(
                padding: EdgeInsets.fromLTRB(size.width * 0.05, 0, size.width * 0.05, 12),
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

            // Seção do Botão de Ação
            SizedBox(
              width: size.width * 0.7,
              child: GradientButton(
                text: payProvider.buttonText,
                onPressed: (areLocationsReady && payProvider.status != CheckoutStatus.loading)
                    ? () async {
                        // A lógica de ação é disparada aqui
                        final rideProvider = Provider.of<RideProvider>(context, listen: false);
                        
                        await payProvider.handlePaymentAction(
                          origin: rideProvider.originPosition!,
                          destination: rideProvider.destinationPosition!,
                          vehicleCategory: selectedCar, context:  context,
                        );

                        // Se o pagamento for confirmado com sucesso, notifica a tela principal
                        if (payProvider.status == CheckoutStatus.paymentConfirmed) {
                          onPaymentConfirmed();
                        } 
                        // Se houver erro, mostra uma SnackBar
                        else if (payProvider.status == CheckoutStatus.error && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text("Erro: ${payProvider.errorMessage}")),
                          );
                        }
                      }
                    : null, // Botão desabilitado
              ),
            ),
          ],
        );
      },
    );
  }
}

