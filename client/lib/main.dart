import 'package:material_ui/material_ui.dart';
import 'package:client/features/auth/auth_controller.dart';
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
  @override
  void initState() {
    super.initState();
    widget.auth.restore(); // check the saved token once, at start
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      controller: widget.auth,
      child: MaterialApp(
        title: 'PLGRM',
        theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
        home: const StartScreen(),
      ),
    );
  }
}
