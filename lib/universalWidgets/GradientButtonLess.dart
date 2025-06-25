import 'package:flutter/material.dart';

class GradientButtonLess extends StatelessWidget {
  final String? text; // Texto do botão (opcional)
  final VoidCallback? onPressed; // Função ao clicar
  final double borderRadius; // Raio da borda
  final EdgeInsets padding; // Padding interno
  final Widget? child; // Conteúdo personalizado

  const GradientButtonLess({
    super.key,
    this.text,
    required this.onPressed,
    this.borderRadius = 8.0, // Borda levemente ajustada para um botão menor
    this.padding = const EdgeInsets.symmetric(vertical: 10, horizontal: 20), // Padding menor
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF00b0f0),
              Color(0xFF0770B2),
              Color(0xFF0a488c),
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 3, // Blur mais suave para um botão menor
              offset: const Offset(0, 2), // Sombra ajustada
            ),
          ],
        ),
        child: Center(
          child: child ??
              Text(
                text ?? '',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12, // Fonte menor para o texto
                  fontWeight: FontWeight.bold,
                ),
              ),
        ),
      ),
    );
  }
}
