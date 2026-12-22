import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/auth/token_storage.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:client/main.dart';

/// Keeps the token in a plain field: the real secure storage needs a phone.
class FakeTokenStorage implements TokenStorage {
  FakeTokenStorage([this.token]);

  String? token;

  @override
  Future<void> saveToken(String token) async => this.token = token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> deleteToken() async => token = null;
}

/// [child] inside the same scopes as the real app (see main.dart).
Widget withScopes(Widget child, {AuthController? auth}) {
  final a = auth ?? AuthController(tokens: FakeTokenStorage());
  return AppScopes(
    auth: a,
    saved: SavedPrograms(BoardsApi(a), a),
    child: child,
  );
}
