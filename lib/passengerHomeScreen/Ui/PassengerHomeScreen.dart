import 'package:flutter/material.dart';
import 'PassengerHomeState.dart'; // Importando o estado separado

class PassengerHomeScreen extends StatefulWidget {
  final String? selectedCar; // agora pode ser null

  const PassengerHomeScreen({Key? key, this.selectedCar = ''})
      : super(key: key);

  @override
  PassengerHomeScreenState createState() => PassengerHomeScreenState();
}
