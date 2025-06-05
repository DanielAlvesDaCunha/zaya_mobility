import 'package:flutter/material.dart';

class CarOptionsList extends StatelessWidget {
  final String selectedCar;
  final Function(String) onSelectCar;
  final Size size;

  const CarOptionsList({
    Key? key,
    required this.selectedCar,
    required this.onSelectCar,
    required this.size,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final carOptions = [
      {'name': 'SytMob', 'description': '4 lugares', 'icon': Icons.directions_car},
      {'name': 'SytComf', 'description': 'Luxo', 'icon': Icons.car_rental},
      {
        'name': 'SytPlus',
        'description': '7 lugares',
        'icon': Icons.airline_seat_recline_extra
      },
      
      {
        'name': 'SytGreen',
        'description': 'Elétricos',
        'icon': Icons.electric_car
      },
      {
        'name': 'SytLux',
        'description': 'Confortáveis',
        'icon': Icons.event_seat
      },
    ];

    return Container(
      height: size.height * 0.12,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: carOptions.map((car) {
          final isSelected =
              car['name'].toString().toLowerCase() == selectedCar.toLowerCase();
          return GestureDetector(
            onTap: () {
              if (selectedCar.toLowerCase() == car['name'].toString().toLowerCase()) {
                // Desmarcar o carro selecionado
                onSelectCar('');
                print('Carro desmarcado: ${car['name']}');
              } else {
                // Selecionar um novo carro
                onSelectCar(car['name'] as String);
                print('Carro selecionado: ${car['name']}');
              }
            },
            child: Container(
              width: size.width * 0.25,
              margin: EdgeInsets.symmetric(horizontal: size.width * 0.02),
              decoration: BoxDecoration(
                color: isSelected ? Colors.blue : Colors.grey[200],
                borderRadius: BorderRadius.circular(size.width * 0.07),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    car['icon'] as IconData,
                    size: size.width * 0.08,
                    color: isSelected ? Colors.white : Colors.black,
                  ),
                  SizedBox(height: size.height * 0.01),
                  Text(car['name'] as String,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(car['description'] as String,
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
