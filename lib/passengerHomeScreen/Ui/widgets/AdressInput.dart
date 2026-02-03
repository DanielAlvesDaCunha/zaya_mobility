import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

class AddressInput extends StatefulWidget {
  final TextEditingController controller;
  final Function(String) onSubmitted;
  final VoidCallback onDismiss;
  final Size size;
  final String apiKey;
  final VoidCallback? onTap;

  const AddressInput({
    Key? key,
    required this.controller,
    required this.onSubmitted,
    required this.onDismiss,
    required this.size,
    required this.apiKey,
    this.onTap,
  }) : super(key: key);

  @override
  _AddressInputState createState() => _AddressInputState();
}

class _AddressInputState extends State<AddressInput> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  List<Map<String, String>> _suggestedPlaces = [];
  String? _sessionToken;
  final FocusNode _focusNode = FocusNode();
  Timer? _debounceTimer; // Timer para debounce

  @override
  void initState() {
    super.initState();
    // Sempre que o foco mudar, exibir/ocultar sugestões.
    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        // Se já existir texto, exibe sugestões
        final currentText = widget.controller.text.trim();
        if (currentText.isNotEmpty) {
          _getStreetSuggestions(currentText);
        }
      } else {
        // Quando perde foco, remove o overlay
        _removeOverlay();
      }
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel(); // Cancela o timer se existir
    _removeOverlay(); // remove caso ainda exista
    _focusNode.dispose();
    super.dispose();
  }

  void _initSessionToken() {
    if (_sessionToken == null) {
      _sessionToken = const Uuid().v4();
    }
  }

  void _resetSessionToken() {
    _sessionToken = null;
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    widget.onDismiss(); // Notifica o pai
  }

  OverlayEntry _createOverlay() {
    return OverlayEntry(
      builder: (context) => CompositedTransformFollower(
        link: _layerLink,
        showWhenUnlinked: false,

        // Centraliza o overlay abaixo do TextField
        targetAnchor: Alignment.bottomCenter,
        followerAnchor: Alignment.topCenter,

        // Se quiser colar sem espaço, mantenha (0, 0). Se precisar puxar para cima, use (0, -4) etc.
offset: const Offset(0, -1), // sobrepõe 1 px do contorno

        child: Material(
          elevation: 2,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: MediaQuery.of(context).size.width * 0.8,
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: _suggestedPlaces.isNotEmpty
    ? MediaQuery.removePadding(
        context: context,
        removeTop: true,      // <-- tira o padding superior
        child: ListView.builder(
          padding: EdgeInsets.zero,   // garante nenhum outro padding
          itemCount: _suggestedPlaces.length,
          itemBuilder: (context, index) {
            final suggestion = _suggestedPlaces[index];
            return ListTile(
              title: Text(suggestion['description'] ?? ''),
              onTap: () {
                final address = suggestion['description'] ?? '';
                widget.controller.text = address;
                widget.onSubmitted(address);
                _removeOverlay();
                _resetSessionToken();
              },
            );
          },
        ),
      )
    : const Center(child: Text("Sem sugestões")),
          ),
        ),
      ),
    );
  }

  void _showOverlay() {
    // Remove qualquer overlay anterior
    _removeOverlay();
    // Cria um novo
    _overlayEntry = _createOverlay();
    // Insere na árvore de Overlay
    Overlay.of(context)?.insert(_overlayEntry!);
  }

  // Método com debounce para evitar múltiplas chamadas durante digitação
  void _onTextChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _getStreetSuggestions(query);
    });
  }

  Future<void> _getStreetSuggestions(String query) async {
    if (query.isEmpty) {
      setState(() => _suggestedPlaces = []);
      _removeOverlay();
      _resetSessionToken(); // mantém, mas não é usado pelo TomTom
      return;
    }

    /* ───── localização atual para priorizar resultados próximos ───── */
    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      debugPrint("Erro ao obter localização: $e");
      return;
    }

    /* ───── país/idioma dinâmico ───── */
    String countryCode = 'BR';
    String languageParam = 'pt-BR';
    if (position.latitude >= 36.9 &&
        position.latitude <= 42.15 &&
        position.longitude >= -9.5 &&
        position.longitude <= -6.2) {
      countryCode = 'PT';
      languageParam = 'pt-PT';
    }

    /* ───── chamada TomTom Search (typeahead) ───── */
    final encoded = Uri.encodeComponent(query.trim());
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

    try {
      final response = await http.get(uri);

      if (response.statusCode != 200) {
        debugPrint("Erro TomTom Search: ${response.statusCode}");
        return;
      }

      final data = json.decode(response.body);

      if (data['results'] != null) {
        final results = data['results'] as List<dynamic>;
        setState(() {
          _suggestedPlaces = results
              .map<Map<String, String>>((r) {
                final addr = r['address']?['freeformAddress'] as String? ?? '';
                final id = r['id'] as String? ??
                    '${r['position']?['lat']},${r['position']?['lon']}';
                return {'description': addr, 'place_id': id};
              })
              .where((m) => m['description']!.isNotEmpty)
              .toList();
        });
      }
    } catch (e) {
      debugPrint("Erro na requisição TomTom: $e");
      setState(() => _suggestedPlaces = []);
      _removeOverlay();
      return;
    }

    /* ───── exibe/oculta overlay conforme resultados ───── */
    if (_suggestedPlaces.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _showOverlay());
    } else {
      _removeOverlay();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return CompositedTransformTarget(
      link: _layerLink,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: size.width * 0.04),
        child: TextField(
          focusNode: _focusNode,
          controller: widget.controller,
          onChanged: _onTextChanged, // Usa método com debounce
          onTap: () {
            widget.controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: widget.controller.text.length,
            );
            if (widget.onTap != null) {
              widget.onTap!();
            }
          },
          onSubmitted: (value) {
            widget.onSubmitted(value);
            _removeOverlay();
            _resetSessionToken();
          },
          decoration: InputDecoration(
            hintText: 'Escolha seu destino',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(size.width * 0.02),
            ),
          ),
        ),
      ),
    );
  }
}