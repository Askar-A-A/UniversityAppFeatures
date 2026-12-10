import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the login token between app launches, encrypted by the system
/// (Android Keystore / iOS Keychain). Never use plain preferences for it.
class TokenStorage {
  /// Name of the cell the token lives in. Only this class knows it.
  static const _key = 'auth_token';

  final _storage = const FlutterSecureStorage();

  /// After a successful sign-in or registration.
  Future<void> saveToken(String token) async {
    await _storage.write(key: _key, value: token);
  }

  /// At app start. null = nobody has signed in on this phone.
  Future<String?> readToken() async {
    return await _storage.read(key: _key);
  }

  /// On sign-out, or when the server says the token is no longer valid.
  Future<void> deleteToken() async {
    await _storage.delete(key: _key);
  }
}
