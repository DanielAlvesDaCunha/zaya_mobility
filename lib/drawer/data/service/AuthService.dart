// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import 'package:shared_preferences/shared_preferences.dart';
// import 'dart:ui' as ui;

// import 'package:syt/utils/base_url.dart';

// class AuthService {
//   static const String baseUrl = 'https://syt.pt/api/accounts';

//   static Future<void> clearTokensLogout() async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.remove('access_token');
//     await prefs.remove('refresh_token');
//     await prefs.remove('user_name');
//     await prefs.remove('user_email');
//     await prefs.remove('user_photo');
//     print("Tokens e informações do usuário removidos.");
//   }

//   /// Clears all saved tokens and username for session management
//   static Future<void> clearTokens() async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.remove('access_token');
//     await prefs.remove('refresh_token');
//     await prefs.remove('user_name');
//     print("Tokens e nome do usuário removidos.");
//   }

//   /// Saves access and refresh tokens
//   static Future<void> saveTokens(
//       String accessToken, String refreshToken) async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setString('access_token', accessToken);
//     await prefs.setString('refresh_token', refreshToken);
//     print("Tokens salvos com sucesso.");
//   }

//   /// Saves the username for later use
//   static Future<void> saveUserName(String name) async {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.setString('user_name', name);
//     print("Nome do usuário salvo: $name");
//   }

//   /// Retrieves the saved username
//   static Future<String?> getUserName() async {
//     final prefs = await SharedPreferences.getInstance();
//     return prefs.getString('user_name');
//   }

//   /// Logs in the user and saves the necessary details
//   static Future<Map<String, dynamic>> loginUser({
//     required String email,
//     required String password,
//   }) async {
//     try {
//       final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/token/');
//       final response = await http.post(
//         url,
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode({
//           'email': email,
//           'password': password,
//         }),
//       );

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         final accessToken = data['access'];
//         final refreshToken = data['refresh'];

//         // Save tokens
//         await saveTokens(accessToken, refreshToken);

//         // Save the username if present in the response
//         if (data.containsKey('name')) {
//           final userName = data['name'];
//           await saveUserName(userName);
//         }

//         return {'success': true, 'data': data};
//       } else if (response.statusCode == 401) {
//         return {
//           'success': false,
//           'message': 'Credenciais inválidas. Verifique o e-mail e a senha.',
//         };
//       } else if (response.statusCode == 400) {
//         final errorBody = jsonDecode(response.body);
//         return {
//           'success': false,
//           'message': errorBody['detail'] ?? 'Erro de validação no login.',
//         };
//       } else {
//         return {'success': false, 'message': 'Erro desconhecido no login.'};
//       }
//     } catch (e) {
//       return {'success': false, 'message': 'Erro de conexão: $e'};
//     }
//   }

//   /// Registers a new user
//   static Future<Map<String, dynamic>> registerUser({
//     required String name,
//     required String email,
//     required String password,
//     required String gender,
//     required String user_type,
//     required String phoneNumber,
//     required String tax_identification,
//   }) async {
//     try {
//       final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/register/');
//       final body = jsonEncode({
//         'email': email,
//         'name': name,
//         'password': password,
//         'gender': gender,
//         'user_type': user_type,
//         'tax_identification': tax_identification,
//         'phone_number': phoneNumber,
//       });

//       print("Enviando JSON: $body");

//       final response = await http.post(
//         url,
//         headers: {'Content-Type': 'application/json'},
//         body: body,
//       );

//       print('Response status: ${response.statusCode}');
//       print('Response body: ${response.body}');

//       if (response.statusCode == 201) {
//         return {'success': true, 'message': 'Usuário registrado com sucesso.'};
//       } else if (response.statusCode == 400) {
//         final errorBody = jsonDecode(response.body);
//         final errors = errorBody as Map<String, dynamic>;

//         if (errors.containsKey('tax_identification')) {
//           String errorMessage;

//           if (tax_identification.length == 11) {
//             errorMessage =
//                 "O CPF informado é inválido. Verifique e tente novamente.";
//           } else if (tax_identification.length == 9) {
//             errorMessage =
//                 "O NIF informado é inválido. Verifique e tente novamente.";
//           } else {
//             errorMessage = "Coloque um CPF ou NIF válido.";
//           }

//           return {
//             'success': false,
//             'message': errorMessage,
//           };
//         }
//         if (errors.containsKey('name')) {
//           String errorMessage = errors['name'][0];

//           if (errorMessage.contains("This field may not be blank")) {
//             errorMessage = "O campo Nome Completo não pode estar vazio.";
//           }

//           return {
//             'success': false,
//             'message': '$errorMessage',
//           };
//         }
//         if (errors.containsKey('email')) {
//           String errorMessage = errors['email'][0];

//           if (errorMessage.contains("This field may not be blank")) {
//             errorMessage = "O campo de e-mail não pode estar vazio.";
//           } else if (errorMessage.contains("Enter a valid email address")) {
//             errorMessage = "Digite um endereço de e-mail válido.";
//           } else if (errorMessage
//               .contains("user with this email already exists")) {
//             errorMessage = "Já existe um usuário registrado com este e-mail.";
//           }

//           return {
//             'success': false,
//             'message': '$errorMessage',
//           };
//         }
//         if (errors.containsKey('password')) {
//           String errorMessage = errors['password'][0];

//           if (errorMessage.contains("This field may not be blank")) {
//             errorMessage = "O campo de senha não pode estar vazio.";
//           } else if (errorMessage.contains("Ensure this field has at least")) {
//             errorMessage = "A senha deve ter pelo menos 8 caracteres.";
//           }

//           return {
//             'success': false,
//             'message': '$errorMessage',
//           };
//         }

//         if (errors.containsKey('phone_number')) {
//           String errorMessage = errors['phone_number'][0];

//           print("Mensagem de erro retornada: $errorMessage");

//           final String locale =
//               ui.PlatformDispatcher.instance.locale.toString();

//           if (locale.startsWith('pt_BR') &&
//               errorMessage.contains("Ensure this field has")) {
//             errorMessage =
//                 "O número de telefone deve ter 11 dígitos, incluindo o DDD.";
//           } else if (locale.startsWith('pt_PT') &&
//               errorMessage.contains("Ensure this field has")) {
//             errorMessage = "O número de telefone deve ter 9 dígitos.";
//           } else if (errorMessage.contains("Ensure this field has")) {
//             errorMessage = "Número de telefone inválido.";
//           } else {
//             errorMessage =
//                 "O número de telefone precisa ter 11 dígitos, incluindo o DDD.";
//           }

//           return {
//             'success': false,
//             'message': '$errorMessage',
//           };
//         }

//         return {
//           'success': false,
//           'message': errors['detail'] ?? 'Erro desconhecido no registro.',
//         };
//       } else {
//         return {'success': false, 'message': 'Erro desconhecido no registro.'};
//       }
//     } catch (e) {
//       print("Erro na conexão: $e");
//       return {'success': false, 'message': 'Erro de conexão: $e'};
//     }
//   }

//   static Future<Map<String, dynamic>?> getUserInfo() async {
//     try {
//       final token = await getAccessToken();
//       if (token == null) {
//         print("Token de acesso não encontrado.");
//         return null;
//       }

//       final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/user_info/');
//       final response = await http.get(
//         url,
//         headers: {
//           'Content-Type': 'application/json',
//           'Authorization': 'Bearer $token',
//         },
//       );

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         final userName = data['name'];
//         final userEmail = data['email'];
//         final userGender = data['gender'];
//         final userPhoneNumber = data['phone_number'];
//         final userTaxIdentification = data['tax_identification'];

//         final prefs = await SharedPreferences.getInstance();
//         await prefs.setString('user_name', userName);
//         await prefs.setString('user_email', userEmail);
//         await prefs.setString('user_gender', userGender ?? '');
//         await prefs.setString('user_phone_number', userPhoneNumber ?? '');
//         await prefs.setString(
//             'user_tax_identification', userTaxIdentification ?? '');

//         print(
//             "Informações do usuário carregadas: $userName, $userEmail, $userGender, $userPhoneNumber, $userTaxIdentification");
//         return {
//           'name': userName,
//           'email': userEmail,
//           'gender': userGender,
//           'phone_number': userPhoneNumber,
//           'tax_identification': userTaxIdentification
//         };
//       } else {
//         print("Erro ao obter informações do usuário: ${response.body}");
//         return null;
//       }
//     } catch (e) {
//       print("Erro ao fazer a requisição: $e");
//       return null;
//     }
//   }

//   static Future<String?> getAccessToken() async {
//     final prefs = await SharedPreferences.getInstance();
//     return prefs.getString('access_token');
//   }

//   static Future<String?> getRefreshToken() async {
//     final prefs = await SharedPreferences.getInstance();
//     return prefs.getString('refresh_token');
//   }

//   static Future<String?> refreshAccessToken() async {
//     final prefs = await SharedPreferences.getInstance();
//     final refreshToken = prefs.getString('refresh_token');

//     if (refreshToken == null) {
//       print("Erro: Refresh token não encontrado.");
//       await clearTokens();
//       return null;
//     }

//     try {
//       final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/token/refresh/');
//       final response = await http.post(
//         url,
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode({'refresh': refreshToken}),
//       );

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         final newAccessToken = data['access'];
//         await prefs.setString('access_token', newAccessToken);
//         print("Token de acesso atualizado com sucesso: $newAccessToken");
//         return newAccessToken;
//       } else {
//         print("Erro ao atualizar token: ${response.body}");
//         await clearTokens();
//         return null;
//       }
//     } catch (e) {
//       print("Erro ao fazer refresh do token: $e");
//       return null;
//     }
//   }

//   static Future<http.Response> makeAuthenticatedRequest({
//     required String url,
//     required String method,
//     Map<String, String>? headers,
//     dynamic body,
//   }) async {
//     final prefs = await SharedPreferences.getInstance();
//     String? accessToken = prefs.getString('access_token');

//     headers ??= {};
//     headers['Authorization'] = 'Bearer $accessToken';
//     headers['Content-Type'] = 'application/json';

//     http.Response response;

//     try {
//       if (method == 'POST') {
//         response = await http.post(Uri.parse(url),
//             headers: headers, body: jsonEncode(body));
//       } else if (method == 'GET') {
//         response = await http.get(Uri.parse(url), headers: headers);
//       } else {
//         throw Exception('Método HTTP não suportado.');
//       }

//       if (response.statusCode == 401) {
//         final newAccessToken = await refreshAccessToken();
//         if (newAccessToken != null) {
//           headers['Authorization'] = 'Bearer $newAccessToken';

//           if (method == 'POST') {
//             response = await http.post(Uri.parse(url),
//                 headers: headers, body: jsonEncode(body));
//           } else {
//             response = await http.get(Uri.parse(url), headers: headers);
//           }
//         } else {
//           throw Exception('Token expirado e não foi possível renovar.');
//         }
//       }
//       return response;
//     } catch (e) {
//       throw Exception('Erro na requisição: $e');
//     }
//   }

  
// }
