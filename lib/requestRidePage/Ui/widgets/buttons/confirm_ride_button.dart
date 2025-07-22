import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/requestRidePage/data/provider/funcs/ride_provider.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/routes_trip_page.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

class ConfirmRideButton extends StatelessWidget {
  final bool areLocationsReady;
  final String selectedCar;
  final VoidCallback onPaymentConfirmed;

  const ConfirmRideButton({
    Key? key,
    required this.areLocationsReady,
    required this.selectedCar,
    required this.onPaymentConfirmed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<PayForTravelProvider>(
      builder: (context, payProvider, child) {
        return GradientButton(
          text: payProvider.buttonText,
          onPressed: (areLocationsReady && payProvider.status != CheckoutStatus.loading)
              ? () async {
                  final rideProvider = Provider.of<RideProvider>(context, listen: false);
                  
                  await payProvider.handlePaymentAction(
                    origin: rideProvider.originPosition!,
                    destination: rideProvider.destinationPosition!,
                    vehicleCategory: selectedCar, context: context,
                  );

                  if (payProvider.status == CheckoutStatus.paymentConfirmed) {
                    onPaymentConfirmed();
                  } 
                  else if (payProvider.status == CheckoutStatus.error && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Erro: ${payProvider.errorMessage}")),
                    );
                  }
                }
              : null,
        );
      },
    );
  }
}
