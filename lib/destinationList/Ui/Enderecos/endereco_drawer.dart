import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/destinationList/data/provider/favorite_adress_Provider.dart';

class EnderecosScreen extends StatefulWidget {
  const EnderecosScreen({super.key});

  @override
  State<EnderecosScreen> createState() => _EnderecosScreenState();
}

class _EnderecosScreenState extends State<EnderecosScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<FavoriteAddressProvider>().fetchFavoriteAddresses(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<FavoriteAddressProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Endereços favoritos'),
        leading: const BackButton(),
      ),
      body: ListView.builder(
        itemCount: prov.addresses.length,
        itemBuilder: (_, i) {
          final addr = prov.addresses[i];
          return ListTile(
            leading: const Icon(Icons.place, color: Color(0xFF0a488c)),
            title: Text(addr['name'] ?? ''),
            subtitle: Text(addr['address'] ?? ''),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              /* AGORA chama a exclusão via API + refresh local */
              onPressed: () => prov.deleteAddress(addr['id']),
            ),
            onTap: () => _openAddDialog(
              initialId: addr['id'],
              initialName: addr['name'],
              initialAddress: addr['address'],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddDialog,
        child: const Icon(Icons.add),
      ),
    );
  }

  /* --------------------------------------------------------------------- */
  void _openAddDialog({
    int? initialId,
    String? initialName,
    String? initialAddress,
  }) {
    final nameCtrl = TextEditingController(text: initialName ?? '');
    final addrCtrl = TextEditingController(text: initialAddress ?? '');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(initialId == null ? 'Novo endereço' : 'Editar endereço'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            TextField(
              controller: addrCtrl,
              decoration: const InputDecoration(labelText: 'Endereço'),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: const Text('Cancelar'),
            onPressed: () => Navigator.pop(context),
          ),
          ElevatedButton(
            child: const Text('Salvar'),
            onPressed: () async {
              if (nameCtrl.text.isEmpty || addrCtrl.text.isEmpty) return;

              final prov = context.read<FavoriteAddressProvider>();
              bool ok;
              if (initialId == null) {
                ok = await prov.addAddress(
                  name: nameCtrl.text,
                  address: addrCtrl.text,
                );
              } else {
                ok = await prov.updateAddress(
                  id: initialId,
                  name: nameCtrl.text,
                  address: addrCtrl.text,
                );
              }

              if (ok && mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
