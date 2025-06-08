import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sim_card_info/sim_card_info.dart';
import 'package:syt/register/Ui/widgets/tax_field.dart';
import 'package:syt/register/data/provider/Validators.dart';
import 'package:syt/register/Ui/widgets/EmailSuggestions.dart';
import 'package:syt/register/Ui/widgets/GenderDrop.dart';
import 'package:syt/register/Ui/widgets/Terms.dart';
import 'package:syt/register/data/service/RegisterService.dart';
import 'package:syt/universalWidgets/GradientButton.dart';
import 'package:url_launcher/url_launcher.dart';
import 'widgets/CustomTextField.dart';

class RegisterPassenger extends StatefulWidget {
  const RegisterPassenger({super.key});

  @override
  State<RegisterPassenger> createState() => _RegisterPassengerState();
}

class _RegisterPassengerState extends State<RegisterPassenger>
    with WidgetsBindingObserver {
  // Controllers
  final nameController = TextEditingController();
  final cpfOrNifController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final SimCardInfo _simCardInfo = SimCardInfo();

  // Form state
  String cpfOrNifLabel = 'NIF';
  bool defaultIsNif = false;
  bool isManualSelection = false;

  bool nameHasError = false;
  bool cpfOrNifHasError = false;
  bool emailHasError = false;
  bool phoneHasError = false;
  bool passwordHasError = false;
  bool genderHasError = false;

  String? selectedGender;
  bool termsAccepted = false;
  bool isLoading = false;

  String? emailApiError;
  String? phoneApiError;
  String _countryIso = 'PT'; // default Portugal
  int _phoneMaxLength = 9; // default 11 dígitos
  // final String _simulateCountryIso = 'PT';  descomenta para simular para portugal

  @override
  void initState() {
    super.initState();
    _determineDocumentBySim();
  }
  //  Future<void> _determineDocumentBySim() async {
  //   String countryIso = '';
  //   try {
  //     if (_simulateCountryIso.isNotEmpty) {
  //       // Simulação explícita para testes
  //       countryIso = _simulateCountryIso;
  //     } else {
  //       // Leitura real do SIM
  //       final status = await Permission.phone.request();
  //       if (status.isGranted) {
  //         final simInfos = await _simCardInfo.getSimInfo() ?? [];
  //         if (simInfos.isNotEmpty) {
  //           countryIso = simInfos.first.countryIso?.toUpperCase() ?? '';
  //         }
  //       } else {
  //         debugPrint('⚠️ Permissão PHONE negada: $status');
  //       }
  //     }
  //   } on PlatformException catch (e) {
  //     debugPrint('⚠️ PlatformException ao ler SIM: $e');
  //   } catch (e) {
  //     debugPrint('⚠️ erro inesperado ao ler SIM: $e');
  //   }

  //   setState(() {
  //     // 'PT' -> NIF, qualquer outro -> CPF
  //     cpfOrNifLabel = (countryIso == 'PT') ? 'NIF' : 'CPF';
  //   });
  //   debugPrint('▶ Country ISO usado: \$countryIso → LABEL: \$cpfOrNifLabel');
  // }
  /// Detecta o país pelo SIM card usando sim_card_info, com permissão
  Future<void> _determineDocumentBySim() async {
    try {
      final status = await Permission.phone.request();
      if (status.isGranted) {
        final simInfos = await _simCardInfo.getSimInfo() ?? [];
        if (simInfos.isNotEmpty) {
          final iso = simInfos.first.countryIso?.toUpperCase() ?? 'BR';
          setState(() {
            _countryIso = iso;
            // Label de documento
            cpfOrNifLabel = iso == 'PT' ? 'NIF' : 'CPF';
            // Máximo de dígitos de telefone
            _phoneMaxLength = iso == 'PT' ? 9 : 11;
          });
          debugPrint(
              '▶ SIM country: $iso → LABEL: $cpfOrNifLabel, PHONE max: $_phoneMaxLength');
          return;
        }
      }
    } catch (e) {
      debugPrint('⚠️ erro ao ler SIM: $e');
    }
    // Fallback se algo deu errado
    setState(() {
      _countryIso = 'PT';
      cpfOrNifLabel = 'NIF';
      _phoneMaxLength = 9;
    });
  }

  void _validateFields() {
    setState(() {
      nameHasError = nameController.text.trim().isEmpty;
      cpfOrNifHasError = cpfOrNifController.text.trim().isEmpty ||
          (cpfOrNifLabel == 'CPF' &&
              !Validators.validateCPF(cpfOrNifController.text.trim())) ||
          (cpfOrNifLabel == 'NIF' &&
              !Validators.validateNIF(cpfOrNifController.text.trim()));
      emailHasError = emailController.text.trim().isEmpty ||
          !Validators.validateEmail(emailController.text.trim());

      final phoneText = phoneController.text.trim();
      phoneHasError =
          // verifica comprimento exato conforme país
          phoneText.length != _phoneMaxLength ||
              // e também passa o ISO para a validação, se você mantiver essa lógica aí
              !Validators.validatePhoneNumber(phoneText, _countryIso);

      passwordHasError = passwordController.text.trim().isEmpty;
      genderHasError = selectedGender == null || selectedGender!.isEmpty;

      if (emailHasError) emailApiError = null;
      if (phoneHasError) phoneApiError = null;
    });
  }

  String _formatPhoneNumber(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!phone.startsWith('+')) {
      final prefix = _countryIso == 'PT' ? '+351' : '+55';
      return '$prefix$digits';
    }
    return phone;
  }

  Future<void> _register() async {
    _validateFields();
    if ([
      nameHasError,
      cpfOrNifHasError,
      emailHasError,
      phoneHasError,
      passwordHasError,
      genderHasError
    ].any((e) => e)) {
      return;
    }
    if (!termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Você precisa aceitar os Termos de Uso.')));
      return;
    }

    setState(() {
      isLoading = true;
      emailApiError = null;
      phoneApiError = null;
    });

    try {
      final result = await RegisterService.registerUser(
        name: nameController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
        gender: selectedGender ?? 'Não Informado',
        user_type: 'PASSENGER',
        phoneNumber: _formatPhoneNumber(phoneController.text.trim()),
        tax_identification: cpfOrNifController.text.trim(),
      );
      if (result['success']) {
        Navigator.pop(context);
      } else {
        final errors = <String, List<String>>{};
        if (result.containsKey('email')) {
          errors['email'] = List<String>.from(result['email']);
        }
        if (result['errors'] is Map) {
          final e = result['errors'] as Map;
          if (e['email'] != null) {
            errors
                .putIfAbsent('email', () => [])
                .addAll(List<String>.from(e['email']));
          }
          if (e['phone_number'] != null) {
            errors
                .putIfAbsent('phone_number', () => [])
                .addAll(List<String>.from(e['phone_number']));
          }
        }
        if (result.containsKey('phone_number')) {
          errors
              .putIfAbsent('phone_number', () => [])
              .addAll(List<String>.from(result['phone_number']));
        }

        setState(() {
          emailApiError = errors['email']?.join('\n');
          emailHasError = emailApiError != null;
          phoneApiError = errors['phone_number']?.join('\n');
          phoneHasError = phoneApiError != null;
        });
      }
    } catch (e) {
      debugPrint('Erro geral no registro: \$e');
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final double padding = media.width * 0.05;
    final double spacing = media.height * 0.02;
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastro')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomTextField(
              label: 'Nome Completo',
              controller: nameController,
              hasError: nameHasError,
              errorMessage: 'Campo obrigatório',
              onChanged: (v) => setState(() => nameHasError = v.trim().isEmpty),
            ),
            SizedBox(height: spacing),
            TaxField(
              label: cpfOrNifLabel,
              controller: cpfOrNifController,
              hasError: cpfOrNifHasError,
              errorMessage: cpfOrNifHasError
                  ? (cpfOrNifLabel == 'CPF' ? 'CPF inválido.' : 'NIF inválido.')
                  : null,
              onChanged: (_) => _validateFields(),
            ),
            SizedBox(height: spacing),
            EmailWithSuggestions(
              emailController: emailController,
              hasError: emailHasError || emailApiError != null,
              errorMessage:
                  emailApiError ?? (emailHasError ? 'E-mail inválido.' : null),
              onChanged: (_) => _validateFields(),
            ),
            SizedBox(height: spacing),
            GenderDropdown(
              selectedGender: selectedGender ?? '',
              onChanged: (v) => setState(() => selectedGender = v),
            ),
            SizedBox(height: spacing),
            CustomTextField(
              label: 'Número de Telefone com DDD',
              controller: phoneController,
              hasError: phoneHasError || phoneApiError != null,
              errorMessage: phoneApiError ??
                  (phoneHasError
                      ? 'Número de telefone deve ter $_phoneMaxLength dígitos.'
                      : null),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(_phoneMaxLength),
              ],
              onChanged: (_) => _validateFields(),
            ),
            SizedBox(height: spacing),
            CustomTextField(
              label: 'Senha',
              controller: passwordController,
              hasError: passwordHasError,
              errorMessage: 'Campo obrigatório',
              obscureText: true,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              onChanged: (_) => setState(() =>
                  passwordHasError = passwordController.text.trim().isEmpty),
            ),
            SizedBox(height: spacing),
            TermsAndConditions(
              termsAccepted: termsAccepted,
              onChanged: (v) => setState(() => termsAccepted = v ?? false),
              onLinkTap: (url) => launchUrl(Uri.parse(url)),
            ),
            SizedBox(height: spacing),
            Center(
              child: GradientButton(
                text: isLoading ? 'Cadastrando...' : 'Cadastrar',
                onPressed: isLoading ? null : _register,
                isLoading: isLoading,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
