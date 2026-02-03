import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/account_service.dart';

class ChangeTelefoneScreen extends StatefulWidget {
  @override
  _ChangeTelefoneScreenState createState() => _ChangeTelefoneScreenState();
}

class _ChangeTelefoneScreenState extends State<ChangeTelefoneScreen> {
  final _telefoneController = TextEditingController();
  bool _isLoading = false;
  String _errorMessage = '';

  Future<void> _changeTelefone() async {
    setState(() {
      _isLoading = true;
      _errorMessage = ''; // Reseta a mensagem de erro
    });

    final newPhone = _telefoneController.text;

    try {
      // Usando o método updateAccount para atualizar o telefone
      final response = await AccountService.updateAccount(
        email: '',  // Deixe vazio ou passe o email atual
        name: '',   // Deixe vazio ou passe o nome atual
        gender: '', // Deixe vazio ou passe o gênero atual
        phoneNumber: newPhone,  // Novo telefone
        taxIdentification: '', // Deixe vazio ou passe o CPF atual
      );

      if (response != null) {
        Navigator.pop(context);
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Erro ao alterar o telefone. Tente novamente.';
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
        title: Text('Alterar Telefone'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _telefoneController,
              decoration: InputDecoration(
                labelText: 'Telefone',
                errorText: _errorMessage.isNotEmpty ? _errorMessage : null,
              ),
            ),
            SizedBox(height: 32.0),
            _isLoading
                ? Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _changeTelefone,
                    child: Text('Alterar Telefone'),
                  ),
          ],
        ),
      ),
    );
  }
}
