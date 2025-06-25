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
    final carOptions = [
      {'name': 'SytMob',   'description': '4 lugares',     'asset': 'assets/mob.png'},
      {'name': 'SytComf',  'description': 'Luxo',          'asset': 'assets/comf.png'},
      {'name': 'SytPlus',  'description': '7 lugares',     'asset': 'assets/plus.png'},
      {'name': 'SytGreen', 'description': 'Elétricos',     'asset': 'assets/green.png'},
      {'name': 'SytLux',   'description': 'Confortáveis',  'asset': 'assets/lux.png'},
    ];

    final cardWidth  = size.width * 0.24; // 24 % da tela
    final cardHeight = size.height * 0.14;
    final cardRadius = size.width  * 0.07;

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
                  // 1) Bloco do ícone (metade superior)
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: Image.asset(
                          car['asset'] as String,
                          // Se quiser “pintar” PNG monocromático:
                          // color: isSelected ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                  ),
                  // 2) Bloco dos textos (metade inferior)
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
