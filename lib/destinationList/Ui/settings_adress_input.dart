import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

class SettingsAddressInput extends StatefulWidget {
  final TextEditingController controller;
  final Function(String) onSubmitted;
  final String label;
  final String apiKey;
  final String? errorText;

  const SettingsAddressInput({
    Key? key,
    required this.controller,
    required this.onSubmitted,
    required this.label,
    required this.apiKey,
    this.errorText,
  }) : super(key: key);

  @override
  _SettingsAddressInputState createState() => _SettingsAddressInputState();
}

class _SettingsAddressInputState extends State<SettingsAddressInput> {
  List<Map<String, String>> _suggestions = [];
  String? _sessionToken;
  bool _showSuggestions = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        setState(() => _showSuggestions = true);
        if (widget.controller.text.isNotEmpty) {
          _getSuggestions(widget.controller.text);
        }
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _getSuggestions(String input) async {
    if (input.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }

    try {
      // 1. Localização do usuário (para priorizar resultados próximos)
      final Position position = await Geolocator.getCurrentPosition();

      // 2. País e idioma dinâmicos
      String countryCode = "BR";
      String languageParam = "pt-BR";
      if (position.latitude >= 36.9 &&
          position.latitude <= 42.15 &&
          position.longitude >= -9.5 &&
          position.longitude <= -6.2) {
        countryCode = "PT";
        languageParam = "pt-PT";
      }

      // 3. Monta URL TomTom Search (type-ahead)
      final encoded = Uri.encodeComponent(input.trim());
      final uri = Uri.parse(
        'https://api.tomtom.com/search/2/search/$encoded.json'
        '?key=${widget.apiKey}'
        '&typeahead=true'
        '&limit=5'
        '&lat=${position.latitude}'
        '&lon=${position.longitude}'
        '&countrySet=$countryCode'
        '&language=$languageParam',
      );

      // 4. Requisição HTTP
      final response = await http.get(uri);

      if (response.statusCode != 200) return; // erro simples

      final data = json.decode(response.body);

      // 5. Converte resultados para o formato esperado
      if (data['results'] != null) {
        setState(() {
          _suggestions = (data['results'] as List)
              .map<Map<String, String>>((r) => {
                    'description':
                        r['address']?['freeformAddress'] as String? ?? '',
                    'place_id': r['id'] as String? ??
                        '${r['position']?['lat']},${r['position']?['lon']}',
                  })
              .where((m) => m['description']!.isNotEmpty)
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Erro ao buscar sugestões TomTom: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: widget.controller,
          focusNode: _focusNode,
          onChanged: _getSuggestions,
          onTap: () {
            // Seleciona todo o texto ao focar
            widget.controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: widget.controller.text.length,
            );
          },
          decoration: InputDecoration(
            hintText: 'Digite o endereço',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            errorText: widget.errorText, // ← ativa a borda vermelha + label
          ),
        ),
        if (_showSuggestions && _suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            constraints: const BoxConstraints(maxHeight: 200),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _suggestions.length,
              itemBuilder: (context, index) {
                final suggestion = _suggestions[index];
                return ListTile(
                  title: Text(
                    suggestion['description'] ?? '',
                    style: const TextStyle(fontSize: 14),
                  ),
                  onTap: () {
                    // Apenas preenche o campo e fecha as sugestões
                    widget.controller.text = suggestion['description'] ?? '';
                    setState(() {
                      _showSuggestions = false;
                      _suggestions = [];
                    });
                    _focusNode.unfocus();
                    _sessionToken = null;

                    // Não chamamos widget.onSubmitted aqui
                    // para permitir que o usuário escolha
                    // tipo/nome antes de Salvar
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}
