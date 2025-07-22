import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/account_service.dart';

class ChangeCPFScreen extends StatefulWidget {
  @override
  _ChangeCPFScreenState createState() => _ChangeCPFScreenState();
}

class _ChangeCPFScreenState extends State<ChangeCPFScreen> {
  final _cpfController = TextEditingController();
  bool _isLoading = false;
  String _errorMessage = '';

  Future<void> _changeCPF() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final newCpf = _cpfController.text;

    try {
      final response = await AccountService.updateAccount(
        email: '',  // Deixe vazio ou passe o email atual
        name: '',   // Deixe vazio ou passe o nome atual
        gender: '', // Deixe vazio ou passe o gênero atual
        phoneNumber: '',  // Deixe vazio ou passe o telefone atual
        taxIdentification: newCpf, // Novo CPF
      );

      if (response != null) {
        Navigator.pop(context);
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Erro ao alterar o CPF. Tente novamente.';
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
        title: Text('Alterar CPF'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _cpfController,
              decoration: InputDecoration(
                labelText: 'CPF',
                errorText: _errorMessage.isNotEmpty ? _errorMessage : null,
              ),
            ),
            SizedBox(height: 32.0),
            _isLoading
                ? Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _changeCPF,
                    child: Text('Alterar CPF'),
                  ),
          ],
        ),
      ),
    );
  }
}
