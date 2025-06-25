import 'package:flutter/material.dart';

class HamburgerWithBadge extends StatelessWidget {
  const HamburgerWithBadge({
    required this.unreadCount,
    required this.onTap,
    Key? key,
  }) : super(key: key);

  final int unreadCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final media        = MediaQuery.of(context);
    final screenWidth  = media.size.width;
    final screenHeight = media.size.height;

    // ─── Medidas baseadas na largura/altura da tela ────────────────────
    final double buttonDiameter = screenWidth * 0.12;          // ~12 % da largura
    final double borderRadius   = buttonDiameter / 2;          // círculo
    final double iconSize       = buttonDiameter * 0.55;       // 55 % do diâmetro
    final double badgeSize      = buttonDiameter * 0.38;       // 38 %
    final double badgeFont      = badgeSize * 0.42;            // texto dentro
    final double topOffset      = screenHeight * 0.04;         // 3 % da altura
    final double leftOffset     = screenWidth  * 0.06;         // 4 % da largura

    return Positioned(
      top:  media.padding.top + topOffset, // respeita notch/status-bar
      left: leftOffset,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            /*──────── Botão circular ────────*/
            Container(
              width:  buttonDiameter,
              height: buttonDiameter,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(borderRadius),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.10),
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(Icons.menu, size: iconSize, color: Colors.black),
            ),

            /*──────── Badge vermelho ────────*/
            if (unreadCount > 0)
              Positioned(
                top:  -badgeSize / 3,        // metade “pra fora”
                right: -badgeSize / 3,
                child: Container(
                  width:  badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: badgeFont,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
