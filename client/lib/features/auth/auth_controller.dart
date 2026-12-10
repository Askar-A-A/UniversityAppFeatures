import 'package:client/features/auth/auth_api.dart' as api;
import 'package:client/features/auth/auth_models.dart';
import 'package:client/features/auth/token_storage.dart';
import 'package:material_ui/material_ui.dart';

/// The one place that knows who is signed in. Screens listen to it
/// (through [AuthScope]) and rebuild when someone signs in or out.
class AuthController extends ChangeNotifier {
  AuthController({TokenStorage? tokens}) : _tokens = tokens ?? TokenStorage();

  final TokenStorage _tokens;

  String? _token;
  User? _user;
  bool _restoring = true;

  /// The saved token (sent as "Authorization: Bearer ..." later).
  String? get token => _token;

  /// null while signed out, or when the app started offline:
  /// then we have a token but could not ask the server who it belongs to.
  User? get user => _user;

  bool get isSignedIn => _token != null;

  /// True until [restore] finishes at app start.
  bool get restoring => _restoring;

  /// At app start: read the saved token and check it with the server.
  Future<void> restore() async {
    String? saved;
    try {
      saved = await _tokens.readToken();
    } catch (_) {
      // Storage broken or unavailable (e.g. in tests): act as signed out.
      saved = null;
    }
    if (saved != null) {
      _token = saved;
      try {
        final user = await api.fetchMe(saved);
        if (user == null) {
          // The server rejected the token (expired or wrong): sign out.
          await _clear();
        } else {
          _user = user;
        }
      } catch (_) {
        // No internet or server down: keep the token, stay signed in.
      }
    }
    _restoring = false;
    notifyListeners();
  }

  /// Throws [api.AuthException] with a message for the user.
  Future<void> signIn({required String email, required String password}) async {
    final result = await api.login(email: email, password: password);
    await _accept(result);
  }

  /// Throws [api.AuthException] with a message for the user.
  Future<void> signUp({
    required String email,
    required String username,
    required String password,
  }) async {
    final result = await api.register(
      email: email,
      username: username,
      password: password,
    );
    await _accept(result);
  }

  Future<void> signOut() async {
    await _clear();
    notifyListeners();
  }

  Future<void> _accept(AuthResult result) async {
    await _tokens.saveToken(result.token);
    _token = result.token;
    _user = result.user;
    notifyListeners();
  }

  Future<void> _clear() async {
    _token = null;
    _user = null;
    try {
      await _tokens.deleteToken();
    } catch (_) {
      // Nothing more we can do; the token is already forgotten in memory.
    }
  }
}

/// Gives every screen below it access to the [AuthController]:
/// `AuthScope.of(context)`. A screen that calls it is rebuilt
/// automatically when the sign-in state changes.
class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  static AuthController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'No AuthScope above this widget (see main.dart)');
    return scope!.notifier!;
  }

  /// For button handlers: takes the controller without subscribing to it.
  static AuthController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'No AuthScope above this widget (see main.dart)');
    return scope!.notifier!;
  }
}
