import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:syt/destinationList/data/provider/favorite_adress_Provider.dart';
import 'package:syt/destinationList/Ui/settings_adress_input.dart';

enum SettingsView { main, addresses }

class SettingsMenu extends StatefulWidget {
  final VoidCallback onBackTap;

  const SettingsMenu({
    required this.onBackTap,
    super.key,
    required Null Function() onTravelRadiusTap, // Assuming this is still needed
  });

  @override
  State<SettingsMenu> createState() => _SettingsMenuState();
}

class _SettingsMenuState extends State<SettingsMenu> {
  /* ─────────── navegação ─────────── */
  SettingsView _view = SettingsView.main;

  /* ─────────── formulário ─────────── */
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  String? _addrError;
  int? _editingId; // null → novo id → edição

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _view == SettingsView.main ? _main() : _addresses();

  /* ─────────── tela principal ─────────── */
  Widget _main() => Padding(
        padding: const EdgeInsets.only(top: 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header('Ajustes', widget.onBackTap),
            ListTile(
              leading: const Icon(Icons.place),
              title: const Text('Endereços favoritos'),
              onTap: () => setState(() => _view = SettingsView.addresses),
            ),
            // You might have other ListTiles here for other settings
            // e.g., for onTravelRadiusTap if it navigates or does something
          ],
        ),
      );

  /* ─────────── CRUD de endereços ─────────── */
  Widget _addresses() {
    final prov = context.watch<FavoriteAddressProvider>();

    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        children: [
          _header('Endereços', () => setState(() => _view = SettingsView.main)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ...prov.addresses.map(
                  (e) => ListTile(
                    leading: const Icon(Icons.place, color: Color(0xFF0a488c)),
                    title: Text(e['name'] ?? ''),
                    subtitle: Text(e['address'] ?? ''),
                    trailing: Row( // Use a Row for multiple icons
                      mainAxisSize: MainAxisSize.min, // Keep icons compact
                      children: [
                        IconButton( // New Edit Icon
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Editar',
                          onPressed: () => _edit(e),
                        ),
                        IconButton( // Existing Delete Icon
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Excluir',
                          onPressed: () => prov.deleteAddress(e['id']),
                        ),
                      ],
                    ),
                    onTap: () => _edit(e), // Keep or remove based on preference
                  ),
                ),
                const Divider(),

                /* ─────── formulário ─────── */
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nome',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Informe o nome.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      SettingsAddressInput(
                        controller: _addrCtrl,
                        label: 'Endereço',
                        apiKey: dotenv.env['APIMAPS'] ?? '',
                        // onSubmitted: (_) => _save(), // Consider if onSubmitted should trigger _save or just fill
                        onSubmitted: (String selectedAddress) {
                          // If you want to auto-submit when an address is selected from suggestions:
                          // _addrCtrl.text = selectedAddress; // already done by SettingsAddressInput
                          // _save();
                          // OR, if you want the user to explicitly press "Salvar":
                          // Do nothing here, _save() is triggered by the button
                        },
                        errorText: _addrError,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _save,
                        child: Text(_editingId == null ? 'Adicionar Novo Endereço' : 'Salvar Alterações'),
                      ),
                      // Add a "Cancel Edit" or "New Address" button if editing
                      if (_editingId != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: TextButton(
                            onPressed: () {
                              setState(() {
                                _editingId = null;
                                _nameCtrl.clear();
                                _addrCtrl.clear();
                                _addrError = null;
                                _formKey.currentState?.reset();
                              });
                            },
                            child: const Text('Cancelar Edição / Novo'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /* ─────────── salvar (POST / PUT) ─────────── */
  Future<void> _save() async {
    /* valida nome (validator do Form) */
    final formOk = _formKey.currentState!.validate();

    /* valida endereço (campo custom) */
    setState(() {
      _addrError = _addrCtrl.text.trim().isEmpty ? 'Informe o endereço.' : null;
    });

    if (!formOk || _addrError != null) return;

    final prov = context.read<FavoriteAddressProvider>();
    final addr = _addrCtrl.text.trim();
    final name = _nameCtrl.text.trim();

    bool success;
    if (_editingId == null) {
      success = await prov.addAddress(address: addr, name: name);
    } else {
      success = await prov.updateAddress(id: _editingId!, address: addr, name: name);
    }

    if (success) {
      /* limpa */
      setState(() { // Ensure UI updates after clearing
        _editingId = null;
        _nameCtrl.clear();
        _addrCtrl.clear();
        _addrError = null; // Clear error on successful save
        _formKey.currentState!.reset(); // Resets validation state too
      });
       // Optionally, you might want to refresh the list immediately
      // if the provider doesn't automatically do it and notify listeners.
      // context.read<FavoriteAddressProvider>().fetchFavoriteAddresses();
    } else {
      // Handle error, e.g., show a SnackBar
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao salvar endereço. Tente novamente.')),
        );
      }
    }
  }

  /* ─────────── carregar item para edição ─────────── */
  void _edit(Map<String, dynamic> e) {
    setState(() { // Ensure the UI rebuilds to show editing state (e.g., button text)
      _editingId = e['id'] as int;
      _nameCtrl.text = e['name'] ?? '';
      _addrCtrl.text = e['address'] ?? '';
      _addrError = null; // Clear previous errors when starting an edit
    });
  }

  /* ─────────── cabeçalho ─────────── */
  Widget _header(String title, VoidCallback back) => Container(
        // color: const Color.fromARGB(255, 255, 255, 255), // Consider theming or removing if not needed
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16), // Adjusted padding
        child: Row(
          children: [
            IconButton(onPressed: back, icon: const Icon(Icons.arrow_back)),
            const SizedBox(width: 8), // Spacing
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
}