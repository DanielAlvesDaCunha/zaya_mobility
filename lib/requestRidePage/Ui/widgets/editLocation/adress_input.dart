import 'package:flutter/material.dart';

class AddressInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final VoidCallback onTap;

  const AddressInputField({
    Key? key,
    required this.label,
    required this.controller,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TextField(
        controller: controller,
        enabled: false,
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: label,
        ),
        style: TextStyle(
          fontSize: 16,
          color: Colors.black,
        ),
      ),
    );
  }
}
