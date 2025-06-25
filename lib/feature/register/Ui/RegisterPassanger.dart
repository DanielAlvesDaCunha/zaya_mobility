import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' show Permission, PermissionActions, PermissionStatusGetters;
import 'package:syt/feature/register/Ui/widgets/tax_field.dart';
import 'package:syt/feature/register/provider/Validators.dart';
import 'package:syt/feature/register/Ui/widgets/EmailSuggestions.dart';
import 'package:syt/feature/register/Ui/widgets/GenderDrop.dart';
import 'package:syt/feature/register/Ui/widgets/Terms.dart';
import 'package:syt/feature/register/service/RegisterService.dart';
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
  final nameController  = TextEditingController();
  final cpfOrNifController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  // Form state
  String cpfOrNifLabel = 'NIF';   // default Portugal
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

  String _countryIso   = 'PT';
  int    _phoneMaxLength = 9;     // 9 para PT, 11 para BR

  @override
  void initState() {
    super.initState();
    _detectCountry();             // locale + fuso + GPS
  }

  // ========= País: locale → fuso horário → GPS =========
  Future<void> _detectCountry() async {
    String iso = 'PT';

    // 1) Locale (ex.: pt_BR)
    final locale = Platform.localeName;
    if (locale.endsWith('BR')) iso = 'BR';

    // 2) Fuso horário (UTC-2 a UTC-5 = Brasil)
    if (iso == 'PT') {
      final off = DateTime.now().timeZoneOffset.inHours;
      if (off <= -2 && off >= -5) iso = 'BR';
    }

    // 3) GPS
    if (iso == 'PT') {
      try {
        final perm = await Permission.locationWhenInUse.request();
        if (perm.isGranted) {
          final pos = await Geolocator.getCurrentPosition();
          final place = (await placemarkFromCoordinates(
                  pos.latitude, pos.longitude))
              .first;
          if (place.isoCountryCode?.toUpperCase() == 'BR') iso = 'BR';
        }
      } catch (_) {}
    }

    setState(() {
      _countryIso     = iso;
      cpfOrNifLabel   = iso == 'PT' ? 'NIF' : 'CPF';
      _phoneMaxLength = iso == 'PT' ? 9 : 11;
    });

    debugPrint('País detectado (locale/fuso/GPS): $iso');
  }

  // ========= Validação local =========
  void _validateFields() {
    setState(() {
      nameHasError = nameController.text.trim().isEmpty;

      cpfOrNifHasError = cpfOrNifController.text.trim().isEmpty ||
          (cpfOrNifLabel == 'CPF'
              ? !Validators.validateCPF(cpfOrNifController.text.trim())
              : !Validators.validateNIF(cpfOrNifController.text.trim()));

      emailHasError = emailController.text.trim().isEmpty ||
          !Validators.validateEmail(emailController.text.trim());

      phoneHasError = !Validators.validatePhoneNumber(
          phoneController.text.trim(), cpfOrNifLabel);

      passwordHasError = passwordController.text.trim().isEmpty;
      genderHasError = selectedGender == null || selectedGender!.isEmpty;

      if (emailHasError)  emailApiError = null;
      if (phoneHasError)  phoneApiError = null;
    });
  }

  // ========= Formatação internacional (+55 / +351) =========
  String _formatPhoneNumber(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!phone.startsWith('+')) {
      final prefix = _countryIso == 'PT' ? '+351' : '+55';
      return '$prefix$digits';
    }
    return phone;
  }

  // ========= Chamada de registro =========
  Future<void> _register() async {
    _validateFields();
    if ([nameHasError, cpfOrNifHasError, emailHasError, phoneHasError,
         passwordHasError, genderHasError].any((e) => e)) return;

    if (!termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Você precisa aceitar os Termos de Uso.')));
      return;
    }

    setState(() { isLoading = true; emailApiError = phoneApiError = null; });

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
        // mapeia erros da API
        final errors = <String, List<String>>{};
        if (result.containsKey('email')) {
          errors['email'] = List<String>.from(result['email']);
        }
        if (result['errors'] is Map) {
          final e = result['errors'] as Map;
          if (e['email']        != null) errors['email']        = List<String>.from(e['email']);
          if (e['phone_number'] != null) errors['phone_number'] = List<String>.from(e['phone_number']);
        }
        if (result.containsKey('phone_number')) {
          errors['phone_number'] = List<String>.from(result['phone_number']);
        }

        setState(() {
          emailApiError = errors['email']?.join('\n');
          phoneApiError = errors['phone_number']?.join('\n');
          emailHasError = emailApiError  != null;
          phoneHasError = phoneApiError != null;
        });
      }
    } catch (e) {
      debugPrint('Erro geral no registro: $e');
    } finally {
      setState(() => isLoading = false);
    }
  }

  // ========= UI =========
  @override
  Widget build(BuildContext context) {
    final spacing = MediaQuery.of(context).size.height * 0.02;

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
              onChanged: (_) => _validateFields(),
            ),
            SizedBox(height: spacing),
            TaxField(
              label: cpfOrNifLabel,
              controller: cpfOrNifController,
              hasError: cpfOrNifHasError,
              errorMessage: cpfOrNifHasError
                  ? (cpfOrNifLabel == 'CPF'
                      ? 'CPF inválido.' : 'NIF inválido.')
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
                      ? 'Número deve ter $_phoneMaxLength dígitos.'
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
                FilteringTextInputFormatter.deny(RegExp(r'\\s')),
              ],
              onChanged: (_) => _validateFields(),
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
