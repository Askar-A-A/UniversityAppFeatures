import 'dart:convert'; // jsonEncode, jsonDecode

import 'package:http/http.dart' as http; // запросы
import 'package:client/features/auth/auth_models.dart';
import 'package:client/features/catalog/catalog_api.dart' show baseUrl;

/// A sign-in problem the user should see (wrong password, email taken...).
/// No internet is NOT this: then http throws its own exception.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _jsonHeaders = {'Content-Type': 'application/json'};

/// POST /auth/register. 201 = created.
Future<AuthResult> register({
  required String email,
  required String username,
  required String password,
}) async {
  final response = await http.post(
    Uri.parse('$baseUrl/auth/register'),
    headers: _jsonHeaders,
    body: jsonEncode({
      'email': email,
      'username': username,
      'password': password,
    }),
  );
  if (response.statusCode != 201) {
    throw AuthException(_errorMessage(response));
  }
  return AuthResult.fromJson(_decode(response));
}

/// POST /auth/login.
Future<AuthResult> login({
  required String email,
  required String password,
}) async {
  final response = await http.post(
    Uri.parse('$baseUrl/auth/login'),
    headers: _jsonHeaders,
    body: jsonEncode({'email': email, 'password': password}),
  );
  if (response.statusCode != 200) {
    throw AuthException(_errorMessage(response));
  }
  return AuthResult.fromJson(_decode(response));
}

/// GET /auth/me: who owns this token.
/// null = the server rejected the token (expired or wrong): sign out.
/// No internet = http throws: keep the token, the user stays signed in.
Future<User?> fetchMe(String token) async {
  final response = await http.get(
    Uri.parse('$baseUrl/auth/me'),
    headers: {'Authorization': 'Bearer $token'},
  );
  if (response.statusCode == 401) return null;
  if (response.statusCode != 200) {
    throw AuthException(_errorMessage(response));
  }
  return User.fromJson(_decode(response));
}

Map<String, dynamic> _decode(http.Response response) =>
    // utf8: names and errors may contain non-English letters
    jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

/// The server's text from {"detail": "..."}, or a general one.
/// On 422 "detail" is a list of field problems, not a string.
String _errorMessage(http.Response response) {
  try {
    final detail = _decode(response)['detail'];
    if (detail is String) return detail;
  } on FormatException {
    // not JSON (e.g. an HTML error page from a proxy)
  }
  if (response.statusCode == 422) return 'Please check the fields';
  return 'Server error: ${response.statusCode}';
}
