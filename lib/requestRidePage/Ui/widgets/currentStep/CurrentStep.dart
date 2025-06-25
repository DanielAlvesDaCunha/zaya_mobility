import 'package:flutter/material.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

class RideRequestStatusOverlay extends StatelessWidget {
  final double screenHeight;
  final double screenWidth;
  final int currentStep;
  final Animation<double> opacityAnimation;
  final bool isRequestingRide;
  final bool isWaitingDriverAcceptance;
  final VoidCallback onCancel;

  const RideRequestStatusOverlay({
    Key? key,
    required this.screenHeight,
    required this.screenWidth,
    required this.currentStep,
    required this.opacityAnimation,
    required this.isRequestingRide,
    required this.isWaitingDriverAcceptance,
    required this.onCancel,
  }) : super(key: key);

  String getStepTitle(int step) {
    switch (step) {
      case 1:
        return "Procurando Motorista";
      case 2:
        return "Motoristas Encontrados";
      case 3:
        return "Espere o Motorista Confirmar";
      case 4:
        return "Corrida confirmada!";
      default:
        return "";
    }
  }

  String getStepSubtitle(int step) {
    switch (step) {
      case 1:
        return "Procurando motoristas disponíveis...";
      case 2:
        return "Motoristas encontrados! Selecione um para a corrida.";
      case 3:
        return "Espere a resposta do motorista selecionado...";
      case 4:
        return "Motorista confirmado! Preparando sua corrida.";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!(isRequestingRide || isWaitingDriverAcceptance)) return const SizedBox.shrink();

    return Positioned(
      bottom: screenHeight * 0.0020,
      left: screenWidth * 0.001,
      right: screenWidth * 0.001,
      child: Container(
        height: screenHeight * 0.219,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Indicador de progresso com piscar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(5, (index) {
                final Color baseColor = index < currentStep ? Colors.blue : Colors.grey[300]!;
                Widget indicator = Container(
                  height: screenHeight * 0.0065,
                  width: screenWidth * 0.16,
                  decoration: BoxDecoration(
                    color: baseColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                );
                if (index == currentStep - 1) {
                  indicator = FadeTransition(
                    opacity: opacityAnimation,
                    child: indicator,
                  );
                }
                return indicator;
              }),
            ),
            SizedBox(height: screenHeight * 0.01),
            Text(
              getStepTitle(currentStep),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: screenHeight * 0.01),
            Text(
              getStepSubtitle(currentStep),
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            SizedBox(height: screenHeight * 0.01),
            const Divider(),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                text: "Cancelar Solicitação",
                onPressed: onCancel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
