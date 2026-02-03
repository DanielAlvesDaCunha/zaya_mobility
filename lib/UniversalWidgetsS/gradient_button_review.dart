import 'package:flutter/material.dart';

class GradientButtonReview extends StatelessWidget {
  final String? text;
  final VoidCallback? onPressed;          // pode ser null
  final bool disabled;                    // ⬅️ NOVO
  final double borderRadius;
  final EdgeInsets padding;
  final Widget? child;

  const GradientButtonReview({
    super.key,
    this.text,
    required this.onPressed,
    this.disabled = false,                // ⬅️ NOVO
    this.borderRadius = 10.0,
    this.padding = const EdgeInsets.symmetric(vertical: 15),
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: disabled ? null : onPressed,         // ⬅️ bloqueia toque
      child: Opacity(                             // deixa “apagadinho” se off
        opacity: disabled ? 0.5 : 1,
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF00b0f0), Color(0xFF0770B2), Color(0xFF0a488c)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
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
            child: child ??
                Text(
                  text ?? '',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
          ),
        ),
      ),
    );
  }
}
