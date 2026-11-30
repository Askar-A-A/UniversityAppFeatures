import 'package:material_ui/material_ui.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            Text('PLGRM', style: TextStyle(color: Colors.white, fontSize: 42)),
            Text(
              'university selection platform',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
            Text(
              'Vibe. Mode. Life.',
              style: TextStyle(color: Colors.white, fontSize: 40),
            ),
          ],
        ),
      ),
    );
  }
}
