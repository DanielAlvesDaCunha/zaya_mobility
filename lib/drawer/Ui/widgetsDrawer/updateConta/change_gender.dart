import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/account_service.dart';

class ChangeGenderScreen extends StatefulWidget {
  @override
  _ChangeGenderScreenState createState() => _ChangeGenderScreenState();
}

class _ChangeGenderScreenState extends State<ChangeGenderScreen> {
  final _genderController = TextEditingController();
  bool _isLoading = false;
  String _errorMessage = '';

  Future<void> _changeGender() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final newGender = _genderController.text;

    try {
      final response = await AccountService.updateAccount(
        email: '',  // Deixe vazio ou passe o email atual
        name: '',   // Deixe vazio ou passe o nome atual
        gender: newGender,  // Novo gênero
        phoneNumber: '',  // Deixe vazio ou passe o telefone atual
        taxIdentification: '',  // Deixe vazio ou passe o CPF atual
      );

      if (response != null) {
        Navigator.pop(context);
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Erro ao alterar o gênero. Tente novamente.';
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
        title: Text('Alterar Gênero'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _genderController,
              decoration: InputDecoration(
                labelText: 'Gênero',
                errorText: _errorMessage.isNotEmpty ? _errorMessage : null,
              ),
            ),
            SizedBox(height: 32.0),
            _isLoading
                ? Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _changeGender,
                    child: Text('Alterar Gênero'),
                  ),
          ],
        ),
      ),
    );
  }
}
