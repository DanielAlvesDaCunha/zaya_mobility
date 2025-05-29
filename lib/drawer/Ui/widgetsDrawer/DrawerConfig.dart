import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/AccountService.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ContaConfig.dart';
import 'package:syt/payment/Ui/PaymentScreen.dart';
import 'package:syt/historyTrips/Ui/HistoryPage.dart';

class DrawerConfig extends StatefulWidget {
  final VoidCallback onSettingsTap;

  const DrawerConfig({required this.onSettingsTap, Key? key}) : super(key: key);

  @override
  _DrawerConfigState createState() => _DrawerConfigState();
}

class _DrawerConfigState extends State<DrawerConfig> {
  String userName = "Carregando...";
  String userEmail = "Carregando...";
  String userPhoto = "";

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final userInfo = await AccountService.getUserInfo();
    if (userInfo != null) {
      setState(() {
        userName  = userInfo['name']  ?? "Nome não disponível";
        userEmail = userInfo['email'] ?? "E-mail não disponível";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size        = MediaQuery.of(context).size;
    final h           = size.height;
    final w           = size.width;

    // Ajuste essas proporções como fizer mais sentido no seu design:
    final topPad      = h * 0.06;   // 6% da altura
    final sectionPad  = h * 0.02;   // 2% da altura
    final avatarRad   = h * 0.05;   // 5% da altura
    final iconSz      = h * 0.03;   // 3% da altura
    final fontLarge   = h * 0.017;  // 2.2% da altura
    final fontSmall   = h * 0.018;  // 1.8% da altura
    final itemSpacing = h * 0.02;   // 2% da altura
    final horzGap     = w * 0.04;   // 4% da largura

    return SingleChildScrollView(
      padding: EdgeInsets.only(top: topPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ─── Cabeçalho ───────────────────────────────
          Padding(
            padding: EdgeInsets.only(top: sectionPad),
            child: Container(
              padding: EdgeInsets.all(sectionPad),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: avatarRad,
                    backgroundColor: Colors.blue,
                    backgroundImage: userPhoto.isNotEmpty
                        ? NetworkImage(userPhoto)
                        : null,
                    child: userPhoto.isEmpty
                        ? Icon(Icons.person,
                            size: avatarRad * 1.2, color: Colors.white)
                        : null,
                  ),
                  SizedBox(width: horzGap),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          fontSize: fontLarge,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: itemSpacing / 2),
                      Text(
                        userEmail,
                        style: TextStyle(
                          fontSize: fontSmall,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: itemSpacing),

          // ─── Itens do menu ──────────────────────────
          ListView(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            children: [
              _buildTile(Icons.account_circle, "Conta", iconSz, fontLarge, () {
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ContaConfig()));
              }),
              _buildTile(Icons.wallet, "Pagamentos", iconSz, fontLarge, () {
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const PaymentScreen()));
              }),
              _buildTile(Icons.location_on, "Viagens", iconSz, fontLarge, () {
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const TravelHistoryScreen()));
              }),
              _buildTile(Icons.help, "Ajuda", iconSz, fontLarge, null),
              _buildTile(Icons.settings, "Ajustes", iconSz, fontLarge, widget.onSettingsTap),
              _buildTile(Icons.group, "Convide Amigos", iconSz, fontLarge, null),
              _buildTile(Icons.directions_car, "Seja Motorista", iconSz, fontLarge, null),
            ],
          ),

          // ─── Fechar Drawer ──────────────────────────
          Padding(
            padding: EdgeInsets.only(bottom: sectionPad),
            child: ListTile(
              title: Center(
                child: Text(
                  "Fechar",
                  style: TextStyle(
                    fontSize: fontLarge,
                    color: Colors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              onTap: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  ListTile _buildTile(
    IconData icon,
    String text,
    double iconSize,
    double fontSize,
    VoidCallback? onTap,
  ) {
    return ListTile(
      leading: Icon(icon, size: iconSize),
      title: Text(text, style: TextStyle(fontSize: fontSize)),
      onTap: onTap,
    );
  }
}
