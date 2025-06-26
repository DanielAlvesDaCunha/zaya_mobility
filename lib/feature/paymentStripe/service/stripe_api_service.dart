import 'dart:convert';
import 'package:http/http.dart' as http;

class StripeApiService {
  // QUANDO A SUA API ESTIVER PRONTA, MUDE ESTA URL BASE
  final String _baseUrl = 'https://sua-api.syt.pt/api/stripe';

  Future<http.Response> post(String endpoint, Map<String, dynamic> body) async {
    final url = Uri.parse('$_baseUrl/$endpoint');
    return await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(body),
    );
  }

  // Poderia ter métodos para GET, PUT, etc. também
}