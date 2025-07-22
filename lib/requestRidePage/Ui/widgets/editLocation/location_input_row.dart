import 'package:flutter/material.dart';

class LocationInputCard extends StatelessWidget {
  final Size size;
  final TextEditingController originController;
  final TextEditingController destinationController;
  final VoidCallback onEditOrigin;
  final VoidCallback onEditDestination;

  const LocationInputCard({
    Key? key,
    required this.size,
    required this.originController,
    required this.destinationController,
    required this.onEditOrigin,
    required this.onEditDestination,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: EdgeInsets.all(size.width * 0.04),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLocationInputRow(
              size: size,
              controller: originController,
              isOrigin: true,
              color: Colors.blue,
              hint: 'Origem',
              onEdit: onEditOrigin,
            ),
            Divider(height: size.height * 0.02),
            _buildLocationInputRow(
              size: size,
              controller: destinationController,
              isOrigin: false,
              color: Colors.orange,
              hint: 'Destino',
              onEdit: onEditDestination,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationInputRow({
    required Size size,
    required TextEditingController controller,
    required bool isOrigin,
    required Color color,
    required String hint,
    required VoidCallback onEdit,
  }) {
    return Row(
      children: [
        Container(
          width: size.width * 0.035,
          height: size.width * 0.035,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: size.width * 0.03),
        Flexible(
          child: GestureDetector(
            onTap: onEdit,
            child: TextField(
              controller: controller,
              enabled: false,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
              ),
              style: TextStyle(
                fontSize: size.width * 0.04,
                color: Colors.black,
              ),
            ),
          ),
        ),
      ],
    );
  }
}