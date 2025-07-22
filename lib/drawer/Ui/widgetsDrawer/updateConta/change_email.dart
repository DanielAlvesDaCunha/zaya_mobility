import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/account_service.dart';

class ChangeEmailScreen extends StatefulWidget {
  @override
  _ChangeEmailScreenState createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends State<ChangeEmailScreen> {
  final _emailController = TextEditingController();
  bool _isLoading = false;
  String _errorMessage = '';

  Future<void> _changeEmail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = ''; // Reseta a mensagem de erro
    });

    final newEmail = _emailController.text;

    try {
      // Usando o método updateAccount para atualizar o email.
      final response = await AccountService.updateAccount(
        email: newEmail,  // Novo email
        name: '',  // Deixe vazio ou passe o nome atual
        gender: '', // Deixe vazio ou passe o gênero atual
        phoneNumber: '', // Deixe vazio ou passe o telefone atual
        taxIdentification: '', // Deixe vazio ou passe o CPF atual
      );

      if (response != null) {
        // Sucesso
        Navigator.pop(context); // Retorna à tela anterior após sucesso
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Erro ao alterar o email. Tente novamente.';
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
        title: Text('Alterar E-mail'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _emailController,
              decoration: InputDecoration(
                labelText: 'E-mail',
                errorText: _errorMessage.isNotEmpty ? _errorMessage : null,
              ),
            ),
            SizedBox(height: 32.0),
            _isLoading
                ? Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _changeEmail,
                    child: Text('Alterar E-mail'),
                  ),
          ],
        ),
      ),
    );
  }
}
