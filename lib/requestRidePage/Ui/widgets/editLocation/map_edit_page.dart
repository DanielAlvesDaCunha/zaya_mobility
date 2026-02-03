import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:syt/universalWidgets/GradientButton.dart';
import 'package:uuid/uuid.dart';

class MapEditPage extends StatefulWidget {
  final LatLng initialLocation;
  final String title;

  const MapEditPage({
    Key? key,
    required this.initialLocation,
    required this.title,
  }) : super(key: key);

  @override
  _MapEditPageState createState() => _MapEditPageState();
}

class _MapEditPageState extends State<MapEditPage> {
  late LatLng _selectedLocation;
  final TextEditingController _addressController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  GoogleMapController? _mapController;
  bool _showSuggestions = false;
  List<Map<String, String>> _suggestions = [];
  String? _sessionToken;
  final Uuid _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;
    _reverseGeocode(_selectedLocation);
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      setState(() => _showSuggestions = true);
      if (_addressController.text.isNotEmpty) {
        _getSuggestions(_addressController.text);
      }
    }
  }

  void _initSessionToken() {
    if (_sessionToken == null) _sessionToken = _uuid.v4();
  }

  void _resetSessionToken() {
    _sessionToken = null;
  }

  Future<void> _getSuggestions(String input) async {
    if (input.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    _initSessionToken();
    try {
      Position position = await Geolocator.getCurrentPosition();
      String countryCode = 'BR';
      String languageParam = 'pt-BR';
      if (position.latitude >= 36.9 &&
          position.latitude <= 42.15 &&
          position.longitude >= -9.5 &&
          position.longitude <= -6.2) {
        countryCode = 'PT';
        languageParam = 'pt-PT';
      }
      String encoded = Uri.encodeComponent(input.trim());
      final uri = Uri.parse(
        'https://api.tomtom.com/search/2/search/$encoded.json'
        '?key=${dotenv.env['TOMTOM_API_KEY']}'
        '&typeahead=true'
        '&limit=5'
        '&lat=${position.latitude}'
        '&lon=${position.longitude}'
        '&countrySet=$countryCode'
        '&language=$languageParam'
        '&sessionToken=$_sessionToken',
      );
      final response = await http.get(uri);
      if (response.statusCode != 200) return;
      final data = json.decode(response.body);
      if (data['results'] != null) {
        final raw = (data['results'] as List)
            .map<Map<String, String>>((r) => {
                  'description': r['address']?['freeformAddress'] ?? '',
                  'place_id': r['id'] ?? '',
                })
            .where((m) => m['description']!.isNotEmpty)
            .toList();
        final filtered = raw
            .where((m) => m['description'] != 'Endereço não encontrado')
            .toList();
        setState(() => _suggestions = filtered);
      }
    } catch (e) {
      debugPrint('Erro ao buscar sugestões: \$e');
    }
  }

  Future<void> _reverseGeocode(LatLng pos) async {
  try {
    final placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
    if (placemarks.isNotEmpty) {
      final p = placemarks.first;

      // Lógica de formatação segura para evitar vírgulas duplas
      String street = p.thoroughfare ?? '';
      String streetNumber = p.subThoroughfare ?? '';
      String city = p.locality ?? '';
      String postalCode = p.postalCode ?? '';
      String country = p.country ?? '';

      if (streetNumber.isNotEmpty && street.contains(streetNumber)) {
        streetNumber = '';
      }
      String fullStreet = streetNumber.isNotEmpty ? "$street $streetNumber" : street;

      final addressParts = [
        fullStreet,
        city,
        postalCode,
        country
      ];

      final address = addressParts.where((part) => part.isNotEmpty).join(', ');

      setState(() => _addressController.text = address);
    }
  } catch (e) {
    debugPrint('Reverse geocode failed: $e');
  }
}

  Future<void> _forwardGeocode(String address) async {
    try {
      final locations = await locationFromAddress(address);
      if (locations.isNotEmpty) {
        final loc = locations.first;
        final newPos = LatLng(loc.latitude, loc.longitude);
        setState(() {
          _selectedLocation = newPos;
          _showSuggestions = false;
          _suggestions = [];
        });
        _resetSessionToken();
        _mapController?.animateCamera(
          CameraUpdate.newLatLng(newPos),
        );
        final placemarks =
            await placemarkFromCoordinates(newPos.latitude, newPos.longitude);
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final formatted = '${p.street}, ${p.subLocality}, ${p.locality}';
          setState(() => _addressController.text = formatted);
        }
      }
    } catch (e) {
      debugPrint('Forward geocode failed: \$e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erro ao buscar coordenadas')),
      );
    }
  }

  void _onMapTap(LatLng position) {
    setState(() {
      _selectedLocation = position;
      _showSuggestions = false;
      _suggestions = [];
    });
    _reverseGeocode(position);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: widget.initialLocation,
              zoom: 15,
            ),
            onMapCreated: (c) => _mapController = c,
            onTap: _onMapTap,
            markers: {
              Marker(
                markerId: const MarkerId('sel'),
                position: _selectedLocation,
              ),
            },
          ),
          Positioned(
            top: size.height * 0.135,
            left: size.width * 0.05,
            right: size.width * 0.05,
            child: Column(
              children: [
                Card(
                  elevation: 5,
                  child: TextField(
                    controller: _addressController,
                    focusNode: _focusNode,
                    decoration: InputDecoration(
                      hintText: 'Digite ou edite o endereço',
                      border: InputBorder.none,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: _getSuggestions,
                    onSubmitted: _forwardGeocode,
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
                      itemBuilder: (ctx, i) {
                        final s = _suggestions[i];
                        return ListTile(
                          title: Text(s['description']!),
                          onTap: () {
                            _addressController.text = s['description']!;
                            _forwardGeocode(s['description']!);
                            _focusNode.unfocus();
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: SizedBox(
        height: size.height * 0.07,
        width: size.width * 0.7,
        child: GradientButton(
          text: 'Confirmar',
          borderRadius: size.height * 0.03,
          onPressed: () {
            Navigator.pop(context, {
              'address': _addressController.text,
              'location': _selectedLocation,
            });
          },
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}