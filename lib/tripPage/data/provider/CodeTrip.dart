import 'package:flutter/material.dart';

class TripCodeProvider with ChangeNotifier {
  String? _passengerCode;      // Código enviado pelo backend
  bool _codeValidated = false; // Indica se o motorista já validou o código

  String? get passengerCode => _passengerCode;
  bool get codeValidated => _codeValidated;

  /// Define o código que veio do backend
  void setPassengerCode(String code) {
    _passengerCode = code;
    _codeValidated = false;
    notifyListeners();
  }

  /// Quando chegar a informação do servidor dizendo que o motorista validou
  void setCodeValidated(bool value) {
    _codeValidated = value;
    notifyListeners();
  }

  /// Limpa o código (quando não for mais preciso exibir)
  void clearCode() {
    _passengerCode = null;
    _codeValidated = false;
    notifyListeners();
  }
}
