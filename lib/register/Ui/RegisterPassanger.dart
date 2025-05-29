import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _RegisterPassengerState extends State<RegisterPassenger> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController cpfOrNifController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  String cpfOrNifLabel = "CPF"; // Inicialmente "CPF"
  String? selectedGender;
  bool termsAccepted = false;
  bool isLoading = false;

  // Campos de erro da validação local
  bool nameHasError = false;
  bool cpfOrNifHasError = false;
  bool emailHasError = false;
  bool phoneHasError = false;
  bool passwordHasError = false;
  bool genderHasError = false;
  bool isManualSelection = false;

  // Mensagens de erro vindas da API
  String? emailApiError;
  String? phoneApiError;

  @override
  void initState() {
    super.initState();
    _setDefaultCpfOrNifLabel();
  }

  void _setDefaultCpfOrNifLabel() {
    if (!isManualSelection) {
      // Removi o uso de ui.PlatformDispatcher
      // Por isso deixei um valor padrão fixo, pode ajustar se quiser
      setState(() {
        cpfOrNifLabel = "CPF"; // ou "NIF" se quiser padrão PT
      });
    }
  }

  void _validateFields() {
    setState(() {
      nameHasError = nameController.text.trim().isEmpty;
      cpfOrNifHasError = cpfOrNifController.text.trim().isEmpty ||
          (cpfOrNifLabel == "CPF" &&
              !Validators.validateCPF(cpfOrNifController.text.trim())) ||
          (cpfOrNifLabel == "NIF" &&
              !Validators.validateNIF(cpfOrNifController.text.trim()));
      emailHasError = emailController.text.trim().isEmpty ||
          !Validators.validateEmail(emailController.text.trim());
      phoneHasError = !Validators.validatePhoneNumber(
          phoneController.text.trim(), cpfOrNifLabel);
      passwordHasError = passwordController.text.trim().isEmpty;
      genderHasError = selectedGender == null || selectedGender!.isEmpty;

      // Limpa erros da API se os campos locais estiverem inválidos
      if (emailHasError) emailApiError = null;
      if (phoneHasError) phoneApiError = null;
    });
  }

  String _formatPhoneNumber(String phoneNumber) {
    phoneNumber = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (!phoneNumber.startsWith('+')) {
      return cpfOrNifLabel == "CPF" ? '+55$phoneNumber' : '+351$phoneNumber';
    }
    return phoneNumber;
  }

  void _register() async {
  _validateFields();

  // Se tiver erro local, não tenta registrar
  if (nameHasError ||
      cpfOrNifHasError ||
      emailHasError ||
      phoneHasError ||
      passwordHasError ||
      genderHasError) {
    return;
  }

  if (!termsAccepted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Você precisa aceitar os Termos de Uso."),
      ),
    );
    return;
  }

  setState(() {
    isLoading = true;
    // Limpa erros da API antes de tentar
    emailApiError = null;
    phoneApiError = null;
  });

  try {
    final result = await RegisterService.registerUser(
      name: nameController.text.trim(),
      email: emailController.text.trim(),
      password: passwordController.text.trim(),
      gender: selectedGender ?? "Não Informado",
      user_type: "PASSENGER",
      phoneNumber: _formatPhoneNumber(phoneController.text.trim()),
      tax_identification: cpfOrNifController.text.trim(),
    );

    if (result['success']) {
      Navigator.pop(context);
    } else {
      print("Resposta da API: $result");

      final Map<String, List<String>> errors = {};

      if (result.containsKey('email')) {
        errors['email'] = List<String>.from(result['email']);
      }

      if (result.containsKey('errors') && result['errors'] is Map) {
        final Map errMap = result['errors'];

        if (errMap.containsKey('email')) {
          errors.putIfAbsent('email', () => []);
          errors['email']!.addAll(List<String>.from(errMap['email']));
        }
        if (errMap.containsKey('phone_number')) {
          errors.putIfAbsent('phone_number', () => []);
          errors['phone_number']!
              .addAll(List<String>.from(errMap['phone_number']));
        }
      }

      if (result.containsKey('phone_number')) {
        errors.putIfAbsent('phone_number', () => []);
        errors['phone_number']!
            .addAll(List<String>.from(result['phone_number']));
      }

      setState(() {
        if (errors.containsKey('email')) {
          String errorMessage = errors['email']!.join('\n');
          print('Erro email: $errorMessage');
          emailApiError = errorMessage;
          emailHasError = true;
        } else {
          emailApiError = null;
          emailHasError = false;
        }

        if (errors.containsKey('phone_number')) {
          String errorMessage = errors['phone_number']!.join('\n');
          print('Erro telefone: $errorMessage');
          phoneApiError = errorMessage;
          phoneHasError = true;
        } else {
          phoneApiError = null;
          phoneHasError = false;
        }
      });
    }
  } catch (e) {
    print('Erro geral no registro: $e');
  } finally {
    setState(() {
      isLoading = false;
    });
  }
}


  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      appBar: AppBar(title: const Text("Cadastro")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomTextField(
              label: "Nome Completo",
              controller: nameController,
              hasError: nameHasError,
              errorMessage: "Campo obrigatório",
              onChanged: (value) {
                setState(() {
                  nameHasError = value.trim().isEmpty;
                });
              },
            ),
            Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    label: cpfOrNifLabel,
                    controller: cpfOrNifController,
                    hasError: cpfOrNifHasError,
                    errorMessage: cpfOrNifHasError
                        ? (cpfOrNifLabel == "CPF"
                            ? "CPF inválido. "
                            : "NIF inválido.")
                        : null,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(
                        cpfOrNifLabel == "CPF" ? 11 : 9,
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        cpfOrNifHasError = value.trim().isEmpty ||
                            (cpfOrNifLabel == "CPF" &&
                                !Validators.validateCPF(value)) ||
                            (cpfOrNifLabel == "NIF" &&
                                !Validators.validateNIF(value));
                      });
                    },
                  ),
                ),
              ],
            ),
            EmailWithSuggestions(
              emailController: emailController,
              hasError: emailHasError || emailApiError != null,
              errorMessage:
                  emailApiError ?? (emailHasError ? "E-mail inválido." : null),
              onChanged: (value) {
                setState(() {
                  emailHasError = value.trim().isEmpty ||
                      !Validators.validateEmail(value.trim());
                  emailApiError = null;
                });
              },
            ),
            SizedBox(height: size.height * 0.02),
            GenderDropdown(
              selectedGender: selectedGender ?? '',
              onChanged: (String? value) {
                setState(() {
                  selectedGender = value;
                  genderHasError = selectedGender == null;
                });
              },
              hasError: genderHasError,
            ),
            SizedBox(height: size.height * 0.02),
            CustomTextField(
              label: "Número de Telefone com DDD",
              controller: phoneController,
              hasError: phoneHasError || phoneApiError != null,
              errorMessage: phoneApiError ??
                  (phoneHasError
                      ? (cpfOrNifLabel == "CPF"
                          ? "Número de telefone deve ter 11 dígitos."
                          : "Número de telefone deve ter 9 dígitos.")
                      : null),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(
                  cpfOrNifLabel == "CPF" ? 11 : 9,
                ),
              ],
              onChanged: (value) {
                setState(() {
                  phoneHasError =
                      !Validators.validatePhoneNumber(value, cpfOrNifLabel);
                  phoneApiError = null;
                });
              },
            ),
            CustomTextField(
              label: "Senha",
              controller: passwordController,
              hasError: passwordHasError,
              errorMessage: "Campo obrigatório.",
              obscureText: true,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              onChanged: (value) {
                setState(() {
                  passwordHasError = value.trim().isEmpty;
                });
              },
            ),
            TermsAndConditions(
              termsAccepted: termsAccepted,
              onChanged: (bool? value) {
                setState(() {
                  termsAccepted = value ?? false;
                });
              },
              onLinkTap: (String url) {
                launchUrl(Uri.parse(url));
              },
            ),
            Center(
              child: GradientButton(
                text: isLoading ? "Cadastrando..." : "Cadastrar",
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
