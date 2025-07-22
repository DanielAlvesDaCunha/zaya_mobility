import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CustomTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool hasError;
  final String? errorMessage;
  final bool obscureText;
  final Function(String)? onChanged;
  final List<TextInputFormatter>? inputFormatters;

  const CustomTextField({
    Key? key,
    required this.label,
    required this.controller,
    this.hasError = false,
    this.errorMessage,
    this.obscureText = false,
    this.onChanged,
    this.inputFormatters, TextButton? suffix,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final Color borderColor = hasError ? Colors.red : Colors.grey;
    final Color focusedColor = hasError ? Colors.red : Colors.blue;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: hasError ? Colors.red : Colors.black,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextField(
            controller: controller,
            obscureText: obscureText,
            inputFormatters: inputFormatters,
            onChanged: onChanged,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: focusedColor),
              ),
              errorText: hasError ? errorMessage : null,
              errorStyle: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
