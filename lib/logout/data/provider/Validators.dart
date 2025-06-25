class Validators {
  static bool validateFields(List<String> fields) {
    return fields.every((field) => field.trim().isNotEmpty);
  }

  static bool validateEmail(String email) {
    final regex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    return regex.hasMatch(email);
  }

  static bool validateCPF(String cpf) {
    // Remove caracteres não numéricos
    cpf = cpf.replaceAll(RegExp(r'\D'), '');

    // Verifica se o CPF tem 11 dígitos ou se é formado por números iguais
    if (cpf.length != 11 || RegExp(r'^(\d)\1*$').hasMatch(cpf)) {
      return false;
    }

    // Calcula os dígitos verificadores
    List<int> digits = cpf.split('').map(int.parse).toList();
    int sum1 = 0, sum2 = 0;

    for (int i = 0; i < 9; i++) {
      sum1 += digits[i] * (10 - i);
      sum2 += digits[i] * (11 - i);
    }

    int verifier1 = (sum1 * 10) % 11 % 10;
    int verifier2 = ((sum2 + verifier1 * 2) * 10) % 11 % 10;

    return digits[9] == verifier1 && digits[10] == verifier2;
  }

  static bool validateNIF(String nif) {
    // Remove caracteres não numéricos
    nif = nif.replaceAll(RegExp(r'\D'), '');

    // Verifica se o NIF tem 9 dígitos ou se é formado por números iguais
    if (nif.length != 9 || RegExp(r'^(\d)\1*$').hasMatch(nif)) {
      return false;
    }

    // Calcula o dígito verificador
    List<int> weights = [9, 8, 7, 6, 5, 4, 3, 2];
    int sum = 0;

    for (int i = 0; i < 8; i++) {
      sum += int.parse(nif[i]) * weights[i];
    }

    int verifier = 11 - (sum % 11);
    verifier = verifier >= 10 ? 0 : verifier;

    return int.parse(nif[8]) == verifier;
  }

  static bool validatePhoneNumber(String phoneNumber, String cpfOrNifLabel) {
    // Remove caracteres não numéricos
    phoneNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');

    if (cpfOrNifLabel == "CPF") {
      // Brasil: número deve ter exatamente 11 dígitos
      return phoneNumber.length == 11;
    } else if (cpfOrNifLabel == "NIF") {
      // Portugal: número deve ter exatamente 9 dígitos
      return phoneNumber.length == 9;
    }

    return false; // Caso não seja CPF nem NIF
  }

  static String formatPhoneNumber(String phoneNumber, String cpfOrNifLabel) {
    // Remove caracteres não numéricos
    phoneNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');

    // Adiciona o código do país com base no tipo de documento
    if (!phoneNumber.startsWith('+')) {
      if (cpfOrNifLabel == "CPF" && phoneNumber.length == 11) {
        return '+55$phoneNumber'; // Código do Brasil
      } else if (cpfOrNifLabel == "NIF" && phoneNumber.length == 9) {
        return '+351$phoneNumber'; // Código de Portugal
      }
    }

    return phoneNumber; // Retorna o número original se já estiver formatado
  }
}
