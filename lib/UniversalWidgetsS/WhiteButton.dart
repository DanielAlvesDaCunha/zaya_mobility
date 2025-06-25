import 'package:flutter/material.dart';

class WhiteButton extends StatelessWidget {
  final String? text; // Texto do botão (opcional)
  final VoidCallback onPressed; // Função a ser executada ao clicar
  final double borderRadius; // Raio da borda do botão
  final EdgeInsets padding; // Padding do botão
  final bool isLoading; // Define se o loader será exibido
  final Widget? child; // Conteúdo personalizado do botão (opcional)

  const WhiteButton({
    super.key,
    this.text,
    required this.onPressed,
    this.borderRadius = 10.0,
    this.padding = const EdgeInsets.symmetric(vertical: 15),
    this.isLoading = false,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onPressed, // Desabilita o botão enquanto carrega
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white, // Fundo branco
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.blue, // Cor do loader
                    strokeWidth: 2,
                  ),
                )
              : child ??
                  Text(
                    text ?? '',
                    style: const TextStyle(
                      color: Colors.blue, // Texto em azul escuro
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
        ),
      ),
    );
  }
}
