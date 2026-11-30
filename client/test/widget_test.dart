import 'package:flutter_test/flutter_test.dart';

import 'package:client/main.dart';

void main() {
  testWidgets('Start screen shows name, subtitle and slogan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('PLGRM'), findsOneWidget);
    expect(find.text('university selection platform'), findsOneWidget);
    expect(find.text('Vibe. Mode. Life.'), findsOneWidget);
  });
}
