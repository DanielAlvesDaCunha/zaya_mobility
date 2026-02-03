import 'package:flutter/material.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

class CurrentStepOverlay extends StatelessWidget {
  final double screenHeight;
  final double screenWidth;
  final int currentStep;
  final Animation<double> opacityAnimation;
  final bool isRequestingRide;
  final bool isWaitingDriverAcceptance;
  final VoidCallback onCancel;

  const CurrentStepOverlay({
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
        return "Aguardando Confirmação";
      case 4:
        return "Corrida Confirmada!";
      default:
        return "";
    }
  }

  String getStepSubtitle(int step) {
    switch (step) {
      case 1:
        return "A procurar motoristas disponíveis...";
      case 2:
        return "Selecione um motorista para a corrida.";
      case 3:
        return "Aguarde a resposta do motorista...";
      case 4:
        return "O seu motorista está a caminho!";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!(isRequestingRide || isWaitingDriverAcceptance)) return const SizedBox.shrink();

    final double horizontalPadding = screenWidth * 0.05;
    final double titleFontSize = screenWidth * 0.045;
    final double subtitleFontSize = screenWidth * 0.035;

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        // ⭐ CORREÇÃO AQUI: O padding superior foi aumentado ⭐
        // O valor do 'top' (segundo parâmetro) foi aumentado para dar mais espaço.
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          screenHeight * 0.04, // Mais padding no topo
          horizontalPadding,
          MediaQuery.of(context).padding.bottom + (screenHeight * 0.02), // Padding na base
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
            Row(
              children: List.generate(5, (index) {
                final bool isActive = index < currentStep;
                final bool isCurrent = index == currentStep - 1;

                Widget indicator = Container(
                  height: screenHeight * 0.014,width: screenWidth * 0.16,
                  decoration: BoxDecoration(
                    color: isActive ? Colors.blue : Colors.grey[300]!,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );

                if (isCurrent) {
                  indicator = FadeTransition(
                    opacity: opacityAnimation,
                    child: indicator,
                  );
                }

                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 4 ? 4.0 : 0),
                    child: indicator,
                  ),
                );
              }),
            ),
            SizedBox(height: screenHeight * 0.025),
            Text(
              getStepTitle(currentStep),
              style: TextStyle(
                fontSize: titleFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: screenHeight * 0.01),
            Text(
              getStepSubtitle(currentStep),
              style: TextStyle(
                fontSize: subtitleFontSize,
                color: Colors.grey,
              ),
            ),
            SizedBox(height: screenHeight * 0.025),
            Divider(
              color: Colors.grey[300],
              thickness: 1,
            ),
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
