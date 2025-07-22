import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/conta_config.dart';
import 'package:syt/drawer/data/service/account_service.dart';
import 'package:syt/drawer/data/service/icon/photo_aws_manager.dart';
import 'package:syt/feature/paymentStripe/addAmount/ui/add_amount_screen.dart';
import 'package:syt/feature/paymentStripe/walletScreen/presentation/wallet_screen.dart';
import 'package:syt/historyTrips/Ui/history_page.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/paymentRevolut/Ui/payment_revolut.dart';
import 'package:syt/paymentRevolut/data/provider/payment_provider_revolut.dart';

class DrawerConfig extends StatefulWidget {
  final VoidCallback onSettingsTap;
  const DrawerConfig({required this.onSettingsTap, super.key});

  @override
  State<DrawerConfig> createState() => _DrawerConfigState();
}

class _DrawerConfigState extends State<DrawerConfig> {
  String userName  = 'Carregando…';
  String userEmail = 'Carregando…';
  ImageProvider? avatar;

  @override
  void initState() {
    super.initState();
    UserPhotoService.getUserPhotoProvider().then((img) {
      if (mounted) setState(() => avatar = img);
    });
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final info = await AccountService.getUserInfo();
    if (info != null && mounted) {
      setState(() {
        userName  = info['name']  ?? 'Nome não disponível';
        userEmail = info['email'] ?? 'E-mail não disponível';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size        = MediaQuery.of(context).size;
    final h           = size.height;
    final w           = size.width;

    // proporções
    final avatarRad   = h * 0.05;
    final iconSz      = h * 0.032;
    final fontLarge   = h * 0.02;
    final fontSmall   = h * 0.016;
    final itemSpacing = h * 0.02;
    final fontName   = h * 0.018;

    final totalUnread =
        context.watch<PassengerUnreadMessagesProvider>().totalUnreadMessages;

    return SafeArea(
      child: SizedBox(
        width: w * 0.7,
        height: h,
        child: Column(
          children: [
            /*────────── Cabeçalho ──────────*/
            Padding(
              padding: EdgeInsets.symmetric(vertical: itemSpacing),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: avatarRad,
                    backgroundColor: Colors.blue,
                    backgroundImage: avatar,
                    child: avatar == null
                        ? Icon(Icons.person,
                            size: avatarRad * 1.2, color: Colors.white)
                        : null,
                  ),
                  SizedBox(height: itemSpacing / 2),
                  Text(userName,
                      style: TextStyle(
                          fontSize:fontName, fontWeight: FontWeight.bold)),
                  Text(userEmail,
                      style:
                          TextStyle(fontSize: fontSmall, color: Colors.black54)),
                ],
              ),
            ),
          SizedBox(height: h * 0.02), // espaçamento entre cabeçalho e lista
            /*────────── Lista rolável ──────*/
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(top: itemSpacing),
                children: [
                  //----------------------------------------------------------------
                  ListTile(
                    leading: Icon(Icons.account_circle, size: iconSz),
                    title: Text('Conta', style: TextStyle(fontSize: fontLarge)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ContaConfig()),
                    ),
                  ),
                  //----------------------------------------------------------------
                  ListTile(
                    leading: Icon(Icons.location_on, size: iconSz),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Viagens',
                            style: TextStyle(fontSize: fontLarge)),
                        if (totalUnread > 0)
                          Container(
                            padding: const EdgeInsets.all(1),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            constraints: const BoxConstraints(
                                minWidth: 16, minHeight: 16),
                            alignment: Alignment.center,
                            child: Text(
                              totalUnread > 99 ? '99+' : '$totalUnread',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HistoryPage()),
                    ),
                  ),
                  //----------------------------------------------------------------
                  ListTile(
                    leading: Icon(Icons.wallet, size: iconSz),
                    title: Text('Pagamentos', style: TextStyle(fontSize: fontLarge)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PaymentScreenRevolut()),
                    ),
                  ),
                
                  //----------------------------------------------------------------
                  ListTile(
                    leading: Icon(Icons.help, size: iconSz),
                    title:
                        Text('Ajuda', style: TextStyle(fontSize: fontLarge)),
                    onTap: () {}, // coloque sua navegação se existir
                  ),
                  //----------------------------------------------------------------
                  ListTile(
                    leading: Icon(Icons.settings, size: iconSz),
                    title: Text('Ajustes', style: TextStyle(fontSize: fontLarge)),
                    onTap: widget.onSettingsTap,
                  ),
                ],
              ),
            ),

            /*────────── Botão Fechar fixo ──*/
            Padding(
              padding: EdgeInsets.only(bottom: itemSpacing),
              child: Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Fechar',
                    style: TextStyle(
                      fontSize: fontLarge,
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
