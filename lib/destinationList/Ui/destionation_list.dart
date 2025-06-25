import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/destinationList/data/provider/favorite_adress_Provider.dart';

class DestinationsList extends StatefulWidget {
  final TextEditingController controller;
  final Function(String) onSelectDestination;
  final Size size;
  final GlobalKey<ScaffoldState> scaffoldKey;
  final VoidCallback onSettingsTap;

  const DestinationsList({
    Key? key,
    required this.controller,
    required this.onSelectDestination,
    required this.size,
    required this.scaffoldKey,
    required this.onSettingsTap,
  }) : super(key: key);

  @override
  State<DestinationsList> createState() => _DestinationsListState();
}

class _DestinationsListState extends State<DestinationsList> {
  @override
  void initState() {
    super.initState();
    // primeira carga
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FavoriteAddressProvider>().fetchFavoriteAddresses();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;

    return Consumer<FavoriteAddressProvider>(
      builder: (_, favProv, __) {
        final addresses = favProv.addresses;
        final tiles = <Widget>[];

        if (addresses.isNotEmpty) {
          for (final addr in addresses) {
            final type = (addr['address_type'] ?? '').toUpperCase();
            final labelIcon = switch (type) {
              'HOME' => ('Casa', Icons.home),
              'WORK' => ('Trabalho', Icons.work),
              _ => ('Outro', Icons.location_on),
            };
            final custom = (addr['name'] ?? '').toString().trim();
            final title = custom.isNotEmpty ? custom : labelIcon.$1;

            tiles.add(_buildDestinationTile(
              title,
              addr['address'] ?? '',
              labelIcon.$2,
              size,
            ));
          }
        } else {
          tiles.add(
            ListTile(
              title: Center(
                child: Text(
                  "Nenhum endereço cadastrado. Toque para configurar.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: size.width * .04,
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                ),
              ),
              onTap: widget.onSettingsTap,
            ),
          );
        }

        return SizedBox(
          height: size.height * .25,
          child: ListView(padding: EdgeInsets.zero, children: tiles),
        );
      },
    );
  }

  // --------------------------------------------------------------------------
  Widget _buildDestinationTile(
      String label, String address, IconData icon, Size size) {
    return ListTile(
      leading: Icon(
        icon,
        size: size.width * 0.07,
        color: const Color(0xFF0a488c),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: size.width * 0.045,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        address,
        style: TextStyle(
          fontSize: size.width * 0.035,
        ),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 20,
        color: Color(0xFF0a488c),
      ),
      onTap: () {
        widget.controller.text = address;
        widget.onSelectDestination(address);
      },
    );
  }
}
