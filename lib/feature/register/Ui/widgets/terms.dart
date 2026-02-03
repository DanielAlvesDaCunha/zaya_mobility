import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class TermsAndConditions extends StatelessWidget {
  final bool termsAccepted;
  final void Function(bool?) onChanged;
  final void Function(String) onLinkTap;

  const TermsAndConditions({
    Key? key,
    required this.termsAccepted,
    required this.onChanged,
    required this.onLinkTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: termsAccepted,
          onChanged: onChanged,
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: size.height * 0.01), // Padding responsivo
            child: RichText(
              text: TextSpan(
                text: "Concorda que leu e aceita os termos de ",
                style: const TextStyle(color: Colors.black, fontSize: 14),
                children: [
                  TextSpan(
                    text: "Privacidade",
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () => onLinkTap("https://privacidade.fuzzylab.tech/"),
                  ),
                  const TextSpan(
                    text: " e ",
                    style: TextStyle(color: Colors.black),
                  ),
                  TextSpan(
                    text: "Uso",
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () => onLinkTap("https://termo.fuzzylab.tech/"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
