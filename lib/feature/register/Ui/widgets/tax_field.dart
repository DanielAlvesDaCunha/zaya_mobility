import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:syt/feature/register/Ui/widgets/CustomTextField.dart';

/// Campo personalizado que exibe CPF ou NIF de acordo com a label fornecida
class TaxField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool hasError;
  final String? errorMessage;
  final ValueChanged<String>? onChanged;

  const TaxField({
    Key? key,
    required this.label,
    required this.controller,
    this.hasError = false,
    this.errorMessage,
    this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      label: label,
      controller: controller,
      hasError: hasError,
      errorMessage: errorMessage,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(label == 'CPF' ? 11 : 9),
      ],
      onChanged: onChanged,
    );
  }
}
