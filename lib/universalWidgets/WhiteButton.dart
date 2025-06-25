import 'package:flutter/material.dart';

class WhiteButton extends StatelessWidget {
  final String? text; 
  final VoidCallback onPressed; 
  final double borderRadius; 
  final EdgeInsets padding; 
  final Widget? child; 

  const WhiteButton({
    super.key,
    this.text,
    required this.onPressed,
    this.borderRadius = 8.0,
    this.padding = const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          // Removido o gradient e substituído por cor branca
          color: Colors.white,
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 3,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: child ??
              Text(
                text ?? '',
                style: const TextStyle(
                  color: Color(0xFF0a488c),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
        ),
      ),
    );
  }
}
