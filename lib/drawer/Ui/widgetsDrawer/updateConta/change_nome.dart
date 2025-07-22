import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/account_service.dart';

class ChangeNomeScreen extends StatefulWidget {
  @override
  _ChangeNomeScreenState createState() => _ChangeNomeScreenState();
}

class _ChangeNomeScreenState extends State<ChangeNomeScreen> {
  final _nameController = TextEditingController();
  bool _isLoading = false;
  String _errorMessage = '';

  Future<void> _changeName() async {
  setState(() {
    _isLoading = true;
    _errorMessage = '';
  });

  final newName = _nameController.text;

  try {
    final response = await AccountService.updateAccount(
      email: '',  // Não modifica o email
      name: newName,
      gender: '', // Não modifica o gênero
      phoneNumber: '', // Não modifica o telefone
      taxIdentification: '', // Não modifica o CPF
    );

    if (response != null) {
      Navigator.pop(context); // Retorna à tela anterior após sucesso
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Erro ao alterar o nome. Tente novamente.';
      });
    }
  } catch (e) {
    setState(() {
      _isLoading = false;
      _errorMessage = 'Erro: $e';
    });
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Alterar Nome'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Nome',
                errorText: _errorMessage.isNotEmpty ? _errorMessage : null,
              ),
            ),
            SizedBox(height: 32.0),
            _isLoading
                ? Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _changeName,
                    child: Text('Alterar Nome'),
                  ),
          ],
        ),
      ),
    );
  }
}
