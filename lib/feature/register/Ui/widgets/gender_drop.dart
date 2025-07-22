import 'package:flutter/material.dart';

class GenderDropdown extends StatelessWidget {
  final String? selectedGender;
  final Function(String?) onChanged;
  final bool hasError;

  // GenderValues definido internamente
  static const Map<String, String> genderValues = {
    'Masculino': 'M',
    'Feminino': 'F',
    'Não binário': 'NB',
    'Não Informado': 'NI',
  };

  const GenderDropdown({
    Key? key,
    required this.selectedGender,
    required this.onChanged,
    this.hasError = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Gênero",
          style: TextStyle(
            color:  Colors.black,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        DropdownButtonFormField<String>(
          value: genderValues.entries
              .firstWhere(
                (entry) => entry.value == selectedGender,
                orElse: () => const MapEntry('Não Informado', 'NI'),
              )
              .key,
          hint: const Text('Selecione o gênero'),
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderSide: BorderSide(
                color: Colors.grey,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color:  Colors.grey,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color:  Colors.blue,
              ),
            ),
          ),
          items: genderValues.keys.map((String label) {
            return DropdownMenuItem<String>(
              value: label,
              child: Text(label),
            );
          }).toList(),
          onChanged: (String? newLabel) {
            final newValue = genderValues[newLabel];
            onChanged(newValue);
          },
        ),
        
      ],
    );
  }
}
