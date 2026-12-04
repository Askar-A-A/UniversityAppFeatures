import 'package:flutter_test/flutter_test.dart';

import 'package:client/features/catalog/catalog_screen.dart';
import 'package:client/features/start/choice_sheet.dart';
import 'package:client/features/start/start_screen.dart';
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

  testWidgets('Show options opens the catalog', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('Show options'));
    await tester.pump(); // start the page transition
    await tester.pump(const Duration(seconds: 1)); // finish it

    expect(find.text('Programs'), findsOneWidget);
  });

  test('Result count label', () {
    expect(resultCountLabel(3, 2), '3 options · 2 universities');
    expect(resultCountLabel(1, 1), '1 option · 1 university');
    expect(resultCountLabel(0, 0), '0 options · 0 universities');
  });

  test('Picker button label', () {
    const be = Choice(id: 'BE', name: 'Belgium');
    const gb = Choice(id: 'GB', name: 'United Kingdom');
    String label(List<Choice> c) =>
        choiceLabel(c, empty: 'Country', many: 'countries');

    expect(label([]), 'Country');
    expect(label([be]), 'Belgium');
    expect(label([be, gb]), '2 countries');
  });
}
