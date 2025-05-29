import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/logout/Ui/LogoutConfig.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ChangePassword.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ChangeNome.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ChangeEmail.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ChangeCPF.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ChangeGender.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/updateConta/ChangeTelephone.dart';
import 'package:syt/drawer/data/service/AuthService.dart';

class ContaConfig extends StatefulWidget {
  const ContaConfig({Key? key}) : super(key: key);

  @override
  _ContaConfigState createState() => _ContaConfigState();
}

class _ContaConfigState extends State<ContaConfig> {
  String nome = "Nome não disponível";
  String telefone = "Telefone não disponível";
  String email = "E-mail não disponível";
  String cpf = "CPF não disponível";
  String genero = "Gênero não disponível";

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();

    // Tenta obter as informações do cache
    final cachedName = prefs.getString('user_name');
    final cachedEmail = prefs.getString('user_email');
    final cachedPhone = prefs.getString('user_phone');
    final cachedCPF = prefs.getString('user_cpf');
    final cachedGender = prefs.getString('user_gender');

    setState(() {
      nome = cachedName ?? "Nome não disponível";
      email = cachedEmail ?? "E-mail não disponível";
      telefone = cachedPhone ?? "Telefone não disponível";
      cpf = cachedCPF ?? "CPF não disponível";
      genero = cachedGender ?? "Gênero não disponível";
    });

    // Busca informações do servidor
    final userInfo = await AuthService.getUserInfo();
    print("Resposta da API: $userInfo");
    if (userInfo != null) {
      setState(() {
        nome = userInfo['name'] ?? "Nome não disponível";
        telefone = userInfo['phone_number'] ?? "Telefone não disponível";
        email = userInfo['email'] ?? "E-mail não disponível";
        cpf = userInfo['tax_identification'] ?? "CPF não disponível";
        genero = userInfo['gender'] ?? "Gênero não disponível";
      });

      // Salva os dados no cache
      await prefs.setString('user_name', nome);
      await prefs.setString('user_email', email);
      await prefs.setString('user_phone', telefone);
      await prefs.setString('user_cpf', cpf);
      await prefs.setString('user_gender', genero);
    }
  }

  Widget _buildCard(List<Widget> children) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.0),
      ),
      margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }

  Future<void> _navigateToChangeNome() async {
    print("Chamando a tela de alteração de nome..."); // Debug
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeNomeScreen(),
      ),
    );
    print("Retornou da tela de alteração de nome."); // Debug
  }

  Future<void> _navigateToChangeEmail() async {
    print("Chamando a tela de alteração de e-mail..."); // Debug
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeEmailScreen(),
      ),
    );
    print("Retornou da tela de alteração de e-mail."); // Debug
  }

  Future<void> _navigateToChangeTelefone() async {
    print("Chamando a tela de alteração de telefone..."); // Debug
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeTelefoneScreen(),
      ),
    );
    print("Retornou da tela de alteração de telefone."); // Debug
  }

  Future<void> _navigateToChangeCPF() async {
    print("Chamando a tela de alteração de CPF..."); // Debug
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeCPFScreen(),
      ),
    );
    print("Retornou da tela de alteração de CPF."); // Debug
  }

  Future<void> _navigateToChangeGender() async {
    print("Chamando a tela de alteração de gênero..."); // Debug
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangeGenderScreen(),
      ),
    );
    print("Retornou da tela de alteração de gênero."); // Debug
  }

  Future<void> _navigateToChangePassword() async {
    print("Chamando a tela de alteração de senha..."); // Debug
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChangePasswordScreen(),
      ),
    );
    print("Retornou da tela de alteração de senha."); // Debug
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            height: size.height * 0.4,
            color: Colors.blue,
          ),
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(height: size.height * 0.1),
                Stack(
                  alignment: Alignment.topCenter,
                  clipBehavior: Clip.none,
                  children: [
                    _buildCard([
                      SizedBox(height: size.height * 0.08),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.8),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.star, color: Colors.amber, size: 16),
                              SizedBox(width: 5),
                              Text(
                                "5,00",
                                style: TextStyle(
                                    color: Colors.black, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ListTile(
                        title: const Text("Nome"),
                        trailing: Text(nome),
                        onTap: _navigateToChangeNome,
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text("Telefone"),
                        trailing: Text(telefone),
                        onTap: _navigateToChangeTelefone,
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text("E-mail"),
                        trailing: Text(email),
                        onTap: _navigateToChangeEmail,
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text("CPF"),
                        trailing: Text(cpf),
                        onTap: _navigateToChangeCPF,
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text("Genero"),
                        trailing: Text(genero),
                        onTap: _navigateToChangeGender,
                      ),
                    ]),
                    Positioned(
                      top: -size.width * 0.09,
                      child: Container(
                        width: size.width * 0.20,
                        height: size.width * 0.20,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey,
                        ),
                        child: const CircleAvatar(
                          backgroundColor: Colors.transparent,
                          child: Icon(
                            Icons.camera_alt,
                            size: 40,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                _buildCard([
                  ListTile(
                    title: const Text("Alterar senha"),
                    onTap: _navigateToChangePassword,
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text("Logout"),
                    onTap: () {
                      // chama o novo showLogoutDialog que usa navigatorKey.currentContext
                      LogoutConfig.showLogoutDialog();
                    },
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
