import 'package:material_ui/material_ui.dart';
import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:client/features/start/start_screen.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatefulWidget {
  /// [auth] can be replaced in tests; the app creates its own.
  MyApp({super.key, AuthController? auth}) : auth = auth ?? AuthController();

  final AuthController auth;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final SavedPrograms _saved;

  @override
  void initState() {
    super.initState();
    _saved = SavedPrograms(BoardsApi(widget.auth), widget.auth);
    widget.auth.restore(); // check the saved token once, at start
  }

  @override
  void dispose() {
    _saved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScopes(
      auth: widget.auth,
      saved: _saved,
      child: MaterialApp(
        title: 'PLGRM',
        theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
        home: const StartScreen(),
      ),
    );
  }
}

/// Everything screens reach through the context: who is signed in
/// ([AuthScope]) and which programs are saved ([BoardsScope]).
class AppScopes extends StatelessWidget {
  const AppScopes({
    super.key,
    required this.auth,
    required this.saved,
    required this.child,
  });

  final AuthController auth;
  final SavedPrograms saved;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      controller: auth,
      child: BoardsScope(saved: saved, child: child),
    );
  }
}
