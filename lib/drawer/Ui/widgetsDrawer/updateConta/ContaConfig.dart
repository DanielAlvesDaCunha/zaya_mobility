import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syt/drawer/data/service/AccountService.dart';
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

  final _secureStorage = FlutterSecureStorage();
  static const Map<String, String> _genderMap = {
    'M': 'Masculino',
    'F': 'Feminino',
    'NB': 'Não binário',
    'NI': 'Não Informado',
  };
  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }
  String _getDisplayGender(String? genderCode) {
    if (genderCode == null || genderCode.isEmpty) {
      return "Gênero não disponível";
    }
    return _genderMap[genderCode] ?? genderCode; // Se não achar o código, mostra o próprio código
  }
  Future<void> _loadUserInfo() async {
    // Tenta carregar as informações do armazenamento seguro
    final storedName = await _secureStorage.read(key: 'user_name');
    final storedEmail = await _secureStorage.read(key: 'user_email');
    final storedPhone = await _secureStorage.read(key: 'user_phone_number');
    final storedCPF = await _secureStorage.read(key: 'user_tax_identification');
    final storedGenderCode = await _secureStorage.read(key: 'user_gender');

    // Atualiza a UI com o que tiver no cache.
    // Isso dá uma resposta rápida para o usuário.
    setState(() {
      nome = storedName ?? "Carregando...";
      email = storedEmail ?? "Carregando...";
      telefone = storedPhone ?? "Carregando...";
      cpf = storedCPF ?? "Carregando...";
      genero = _getDisplayGender(storedGenderCode);
    });

    // Caso algum dado do cache esteja faltando, faça a requisição à API
    if (storedName == null || storedEmail == null || storedPhone == null || storedCPF == null || storedGenderCode == null) {
      final userInfo = await AccountService.getUserInfo();
      if (userInfo != null && mounted) {
        final genderCodeFromApi = userInfo['gender'] as String?;
        
        setState(() {
          nome = userInfo['name'] ?? "Nome não disponível";
          telefone = userInfo['phone_number'] ?? "Telefone não disponível";
          email = userInfo['email'] ?? "E-mail não disponível";
          cpf = userInfo['tax_identification'] ?? "CPF não disponível";
          genero = _getDisplayGender(genderCodeFromApi);
        });

        // Armazenar os dados atualizados no Flutter Secure Storage
        // Salva os dados brutos para consistência
        await _secureStorage.write(key: 'user_name', value: nome);
        await _secureStorage.write(key: 'user_email', value: email);
        await _secureStorage.write(key: 'user_phone_number', value: telefone);
        await _secureStorage.write(key: 'user_tax_identification', value: cpf);
        if (genderCodeFromApi != null) {
          await _secureStorage.write(key: 'user_gender', value: genderCodeFromApi);
        }
      }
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

  // Funções para navegação
  Future<void> _navigateToChangeNome() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ChangeNomeScreen()),
    );
  }

  Future<void> _navigateToChangeEmail() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ChangeEmailScreen()),
    );
  }

  Future<void> _navigateToChangeTelefone() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ChangeTelefoneScreen()),
    );
  }

  Future<void> _navigateToChangeCPF() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ChangeCPFScreen()),
    );
  }

  Future<void> _navigateToChangeGender() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ChangeGenderScreen()),
    );
  }

  Future<void> _navigateToChangePassword() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ChangePasswordScreen()),
    );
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
