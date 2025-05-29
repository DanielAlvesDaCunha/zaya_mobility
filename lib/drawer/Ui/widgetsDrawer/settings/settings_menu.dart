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
    required Null Function() onTravelRadiusTap,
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
  int? _editingId; // null → novo id → edição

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
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => prov.deleteAddress(e['id']),
                    ),
                    onTap: () => _edit(e),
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
                        onSubmitted: (_) => _save(),
                        errorText: _addrError, // ← linha nova
                      ),
                      
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _save,
                        child: const Text('Salvar'),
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

    if (_editingId == null) {
      await prov.addAddress(address: addr, name: name);
    } else {
      await prov.updateAddress(id: _editingId!, address: addr, name: name);
    }

    /* limpa */
    _editingId = null;
    _nameCtrl.clear();
    _addrCtrl.clear();
    _formKey.currentState!.reset();
  }

  /* ─────────── carregar item para edição ─────────── */
  void _edit(Map<String, dynamic> e) {
    _editingId = e['id'] as int;
    _nameCtrl.text = e['name'] ?? '';
    _addrCtrl.text = e['address'] ?? '';
    setState(() {
      _addrError = null;
    });
  }

  /* ─────────── cabeçalho ─────────── */
  Widget _header(String title, VoidCallback back) => Container(
        color: const Color.fromARGB(255, 255, 255, 255),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            IconButton(onPressed: back, icon: const Icon(Icons.arrow_back)),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
}
