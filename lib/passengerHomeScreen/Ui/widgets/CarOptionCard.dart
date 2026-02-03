import 'package:flutter/material.dart';

class CarOptionsList extends StatelessWidget {
  final String selectedCar;
  final void Function(String) onSelectCar;
  final Size size;

  const CarOptionsList({
    super.key,
    required this.selectedCar,
    required this.onSelectCar,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    // Tabela com ícones Material
    final carOptions = [
      {
        'name'       : 'SytMob',
        'description': '4 lugares',
        'icon'       : Icons.directions_car_filled,   // carro “cheio”
      },
      {
        'name'       : 'SytComf',
        'description': 'Luxo',
        'icon'       : Icons.car_rental,              // “RENT”
      },
      {
        'name'       : 'SytPlus',
        'description': '7 lugares',
        'icon'       : Icons.directions_car_rounded,  // cantos soft
      },
      {
        'name'       : 'SytGreen',
        'description': 'Elétricos',
        'icon'       : Icons.electric_car,            // plug
      },
      {
        'name'       : 'SytLux',
        'description': 'Confortáveis',
        'icon'       : Icons.time_to_leave,           // alias drive_eta
      },
    ];

    final cardWidth  = size.width * 0.24; // 24 % da largura
    final cardHeight = size.height * 0.14;
    final cardRadius = size.width  * 0.07;
    final iconSide   = size.width  * 0.12; // ⬅ tamanho do ícone

    return SizedBox(
      height: cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: size.width * 0.04),
        separatorBuilder: (_, __) => SizedBox(width: size.width * 0.035),
        itemCount: carOptions.length,
        itemBuilder: (_, index) {
          final car        = carOptions[index];
          final isSelected = car['name'].toString().toLowerCase() ==
                             selectedCar.toLowerCase();

          return GestureDetector(
            onTap: () => onSelectCar(isSelected ? '' : car['name'] as String),
            child: Container(
              width: cardWidth,
              decoration: BoxDecoration(
                color: isSelected ? Colors.blue : Colors.grey[200],
                borderRadius: BorderRadius.circular(cardRadius),
              ),
              child: Column(
                children: [
                  // Metade superior – Ícone centralizado
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: Icon(
                        car['icon'] as IconData,
                        size: iconSide,
                        color: isSelected ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                  // Metade inferior – Textos
                  Expanded(
                    flex: 5,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          car['name'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          car['description'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
