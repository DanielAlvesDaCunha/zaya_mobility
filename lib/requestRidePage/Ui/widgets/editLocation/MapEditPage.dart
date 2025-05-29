import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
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
  GoogleMapController? _mapController;
  final String apiKey = dotenv.env['APIMAPS'] ?? '';
  bool _isUserInteracting = false;

  bool _isExpanded = false; // Estado do card expansível
  String? _sessionToken;
  final Uuid _uuid = const Uuid();
  List<Map<String, String>> _suggestedPlaces = []; // descrição e place_id
  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;

    // Inicializa o texto com o endereço baseado na localização inicial
    _getAddressFromLatLng(
            _selectedLocation.latitude, _selectedLocation.longitude)
        .then((address) {
      setState(() {
        _addressController.text = address; // Apenas atualiza o texto
      });
    });
  }

  // Atualiza a localização ao clicar no mapa
  void _onMapTap(LatLng position) async {
    setState(() {
      _selectedLocation = position;
      _isUserInteracting = false; // Indica que a interação não é manual
    });

    String address =
        await _getAddressFromLatLng(position.latitude, position.longitude);

    setState(() {
      _addressController.text = address; // Atualiza o texto do endereço
      _getStreetSuggestions(address); // Atualiza sugestões, mas não expande
    });
  }

  // Obtém o endereço com base em latitude e longitude
  Future<String> _getAddressFromLatLng(
      double latitude, double longitude) async {
    final String url =
        'https://maps.googleapis.com/maps/api/geocode/json?latlng=$latitude,$longitude&key=$apiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          final components = data['results'][0]['address_components'] as List;

          // Obtém o número da rua (street_number)
          String streetNumber = components.firstWhere(
            (component) => component['types'].contains('street_number'),
            orElse: () => {'long_name': ''},
          )['long_name'];

          // Obtém o nome da rua (route)
          String street = components.firstWhere(
            (component) => component['types'].contains('route'),
            orElse: () => {'long_name': 'Endereço não encontrado'},
          )['long_name'];

          // Retorna o endereço completo com número e nome da rua
          return streetNumber.isNotEmpty ? '$street, $streetNumber' : street;
        }
        return "Endereço não encontrado";
      }
      return "Erro ao buscar endereço: ${response.statusCode}";
    } catch (e) {
      debugPrint("Erro de conexão: $e");
      return "Erro de conexão";
    }
  }

  void _initSessionToken() {
    if (_sessionToken == null) {
      _sessionToken = _uuid.v4();
    }
  }

  void _resetSessionToken() {
    _sessionToken = null;
  }

  // Obtém sugestões de endereços
  Future<void> _getStreetSuggestions(String query) async {
    if (query.isEmpty) {
      setState(() {
        _suggestedPlaces = [];
        _isExpanded = false;
      });
      _resetSessionToken();
      return;
    }

    _initSessionToken();

    // Usar localização atual para melhorar sugestões
    double latitude = _selectedLocation.latitude;
    double longitude = _selectedLocation.longitude;

    final String url =
        'https://maps.googleapis.com/maps/api/place/autocomplete/json?'
        'input=${Uri.encodeComponent(query)}'
        '&key=$apiKey'
        '&language=pt-BR'
        '&location=$latitude,$longitude'
        '&radius=5000'
        '&types=address'
        '&sessiontoken=$_sessionToken';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && data['predictions'] != null) {
          final predictions = data['predictions'] as List<dynamic>;
          setState(() {
            _suggestedPlaces = predictions.map<Map<String, String>>((p) {
              return {
                'description': p['description'] as String,
                'place_id': p['place_id'] as String,
              };
            }).toList();
            _isExpanded = _suggestedPlaces.isNotEmpty;
          });
        } else {
          setState(() {
            _suggestedPlaces = [];
            _isExpanded = false;
          });
        }
      } else {
        debugPrint('Erro na busca de sugestões: ${response.statusCode}');
        setState(() {
          _suggestedPlaces = [];
          _isExpanded = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao buscar sugestões: $e');
      setState(() {
        _suggestedPlaces = [];
        _isExpanded = false;
      });
    }
  }

  Future<void> _updateLocationFromAddress(String address) async {
    final String url =
        'https://maps.googleapis.com/maps/api/geocode/json?address=$address&key=$apiKey';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          final location = data['results'][0]['geometry']['location'];
          setState(() {
            _selectedLocation = LatLng(location['lat'], location['lng']);
          });

          _mapController?.animateCamera(
            CameraUpdate.newLatLng(_selectedLocation),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro ao buscar coordenadas')),
        );
      }
    } catch (e) {
      debugPrint("Erro de conexão: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erro de conexão')),
      );
    }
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
            onMapCreated: (controller) => _mapController = controller,
            onTap: _onMapTap,
            markers: {
              Marker(
                markerId: const MarkerId('selectedLocation'),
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
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: size.width * 0.03,
                      vertical: size.height * 0.01,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _addressController,
                            decoration: const InputDecoration(
                              hintText: 'Digite ou edite o endereço',
                              border: InputBorder.none,
                            ),
                            onTap: () {
                              setState(() {
                                _isUserInteracting =
                                    true; // Indica que o usuário está interagindo
                                _isExpanded = true; // Expande somente ao clicar
                              });
                              _getStreetSuggestions(
                                  _addressController.text); // Obtém sugestões
                            },
                            onChanged: (value) {
                              if (_isUserInteracting) {
                                if (value.isEmpty) {
                                  setState(() {
                                    _isExpanded =
                                        false; // Fecha o card se o texto for apagado
                                  });
                                }
                                _getStreetSuggestions(
                                    value); // Atualiza sugestões
                              }
                            },
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            if (_addressController.text.isNotEmpty) {
                              _updateLocationFromAddress(
                                  _addressController.text);
                            }
                          },
                          icon: const Icon(Icons.search),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: _isExpanded ? size.height * 0.3 : 0,
                  margin: EdgeInsets.only(
                    top: size.height * 0.01,
                    left: size.width * 0.02,
                    right: size.width * 0.02,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 5,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: _isExpanded
                      ? ListView.builder(
                          padding: EdgeInsets.only(
                            top: size.height * 0.01,
                            left: size.width * 0.02,
                          ),
                          itemCount: _suggestedPlaces.length,
                          itemBuilder: (context, index) {
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                  _suggestedPlaces[index]['description'] ?? ''),
                              onTap: () async {
                                final selectedDescription =
                                    _suggestedPlaces[index]['description'] ??
                                        '';
                                _addressController.text = selectedDescription;
                                await _updateLocationFromAddress(
                                    selectedDescription);
                                setState(() {
                                  _isExpanded = false;
                                });
                                _resetSessionToken();
                              },
                            );
                          },
                        )
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: Container(
        margin: EdgeInsets.symmetric(
          horizontal: size.width * 0.05,
          vertical: size.height * 0.02,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size.height * 0.03),
          gradient: const LinearGradient(
            colors: [
              Color(0xFF00b0f0),
              Color(0xFF0770B2),
              Color(0xFF0a488c),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SizedBox(
          width: size.width * 0.5,
          height: size.height * 0.07,
          child: FloatingActionButton.extended(
            onPressed: () {
              Navigator.pop(context, {
                'address': _addressController.text,
                'location': _selectedLocation,
              });
            },
            label: Text(
              'Confirmar',
              style: TextStyle(
                fontSize: size.width * 0.05,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            backgroundColor: Colors.transparent,
            elevation: 0,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
