import 'package:flutter_test/flutter_test.dart';

import 'package:client/features/catalog/catalog_screen.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail_screen.dart';
import 'package:client/features/start/choice_sheet.dart';
import 'package:client/features/start/start_screen.dart';
import 'package:client/main.dart';
import 'package:client/features/auth/auth_controller.dart';

import 'fakes.dart';

void main() {
  testWidgets('Start screen shows name, subtitle and slogan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MyApp(auth: AuthController(tokens: FakeTokenStorage())),
    );

    expect(find.text('PLGRM'), findsOneWidget);
    expect(find.text('university selection platform'), findsOneWidget);
    expect(find.text('Vibe. Mode. Life.'), findsOneWidget);
  });

  testWidgets('Show options opens the catalog', (WidgetTester tester) async {
    await tester.pumpWidget(
      MyApp(auth: AuthController(tokens: FakeTokenStorage())),
    );

    await tester.tap(find.text('Show options'));
    await tester.pump(); // start the page transition
    await tester.pump(const Duration(seconds: 1)); // finish it

    expect(find.byType(CatalogScreen), findsOneWidget);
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

  test('QS label', () {
    expect(
      qsLabel(
        const Qs(subject: 'Economics', year: 2026, rankMin: 25, rankMax: 25),
      ),
      'QS #25 · Economics 2026',
    );
    expect(
      qsLabel(
        const Qs(subject: 'Economics', year: 2026, rankMin: 51, rankMax: 100),
      ),
      'QS 51–100 · Economics 2026',
    );
    expect(
      qsLabel(const Qs(subject: null, year: null, rankMin: 7, rankMax: 7)),
      'QS #7',
    );
  });

  test('Money label', () {
    expect(
      moneyLabel(const Money(amount: 13800, currency: 'EUR')),
      '13800 EUR',
    );
    expect(moneyLabel(null), '—');
  });

  test('Mode, units and housing labels', () {
    expect(modeLabel('balanced'), 'Balanced');
    expect(modeColor('smooth'), isNot(modeColor('focused')));
    expect(unitLabel(25, 'h / week'), '25 h / week');
    expect(unitLabel(null, 'years'), '—');
    expect(housingLabel('not_guaranteed'), 'Not guaranteed');
    expect(housingLabel(null), isNull);
  });
}
