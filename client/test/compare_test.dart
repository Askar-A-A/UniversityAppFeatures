import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/compare_screen.dart';
import 'package:client/features/boards/compare_sheet.dart';
import 'package:client/features/catalog/program_detail.dart';

import 'fakes.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response reply(Object body, int code) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);

Map<String, Object?> money(int amount, String currency) => {
  'amount': amount,
  'currency': currency,
};

/// A full card like GET /boards/{id}/compare sends (no photos).
Map<String, Object?> detailJson(
  int id,
  String university, {
  int? hours,
  Map<String, Object?>? tuition,
  List<Map<String, Object?>> admission = const [],
}) => {
  'id': id,
  'program_name': 'Economics',
  'degree': 'BSc',
  'country': {'code': 'BE', 'name': 'Belgium'},
  'city': 'Leuven',
  'field': {'id': 'economics', 'name': 'Economics'},
  'photos': <String>[],
  'qs': null,
  'university': {'id': id, 'name': university, 'website': null},
  'apply_url': null,
  'life': {
    'seasons': [
      {'name': 'winter', 'months': 3, 'avg_temp_c': 3.0},
    ],
    'nature': ['parks'],
    'city_type': 'University town',
    'campus': null,
    'housing': 'guaranteed',
    'vibe': null,
  },
  'mode': {
    'category': 'balanced',
    'study_hours_per_week': hours,
    'holidays_weeks_per_year': null,
    'duration_years': 3,
  },
  'alumni': <String>[],
  'future': <String>[],
  'admission': admission,
  'cost': {
    'tuition': tuition,
    'food_transport': null,
    'housing': null,
    'total': null,
  },
};

ProgramDetail detail(
  int id, {
  int? hours,
  Map<String, Object?>? tuition,
  List<Map<String, Object?>> admission = const [],
}) => ProgramDetail.fromJson(
  jsonDecode(
    jsonEncode(
      detailJson(
        id,
        'Uni $id',
        hours: hours,
        tuition: tuition,
        admission: admission,
      ),
    ),
  ) as Map<String, dynamic>,
);

/// "Budget picks" with four programs (ids 1–4).
BoardDetail fourPrograms() {
  final json = jsonDecode(fixture('board_2.json')) as Map<String, dynamic>;
  final first = (json['items'] as List).first as Map<String, dynamic>;
  json['items'] = [
    for (var id = 1; id <= 4; id++)
      jsonDecode(jsonEncode(first)) as Map<String, dynamic>
        ..['program'] = {
          ...first['program'] as Map<String, dynamic>,
          'id': id,
          'photos': <String>[],
          'university': {'id': id, 'name': 'Uni $id'},
        },
  ];
  json['item_count'] = 4;
  return BoardDetail.fromJson(json);
}

void main() {
  group('Rows of the table', () {
    test('Mode: numbers get bars, missing values are "No data"', () {
      final rows = compareRows(CompareTab.mode, [
        detail(1, hours: 20),
        detail(2),
      ]);
      final hours = rows.firstWhere((r) => r.label == 'Study hours');
      expect(hours.values, ['20 h / week', null]);
      expect(hours.numbers, [20, null]);
      expect(rows.first.values, ['Balanced', 'Balanced']);
    });

    test('Cost: one scale only for the same currency', () {
      CompareRow tuition(List<ProgramDetail> ps) => compareRows(
        CompareTab.cost,
        ps,
      ).firstWhere((r) => r.label == 'Tuition / year');

      final same = tuition([
        detail(1, tuition: money(1000, 'EUR')),
        detail(2, tuition: money(3000, 'EUR')),
      ]);
      expect(same.values, ['1000 EUR', '3000 EUR']);
      expect(same.numbers, [1000, 3000]);

      // no conversion yet: both amounts shown, but no bars
      final mixed = tuition([
        detail(1, tuition: money(1000, 'EUR')),
        detail(2, tuition: money(9000, 'GBP')),
      ]);
      expect(mixed.values, ['1000 EUR', '9000 GBP']);
      expect(mixed.numbers, isNull);
    });

    test('Entry: every requirement of any program, one row each', () {
      final rows = compareRows(CompareTab.entry, [
        detail(
          1,
          admission: [
            {'code': 'ielts', 'label': 'IELTS', 'value': '6.5'},
            {'code': 'essay', 'label': 'Essay', 'value': null},
          ],
        ),
        detail(
          2,
          admission: [
            {'code': 'ielts', 'label': 'IELTS', 'value': '7.0'},
          ],
        ),
      ]);
      expect(rows.map((r) => r.label), ['IELTS', 'Essay']);
      expect(rows[0].values, ['6.5', '7.0']);
      expect(rows[1].values, ['Required', null]);
    });
  });

  test('The request repeats program_ids and keeps the order', () async {
    late Uri asked;
    final auth = AuthController(tokens: FakeTokenStorage('good'));
    await http.runWithClient(
      () async {
        await auth.restore();
        final programs = await BoardsApi(auth).compare(2, [5, 1]);
        expect(programs.map((p) => p.id), [5, 1]);
      },
      () => MockClient((request) async {
        if (request.url.path == '/auth/me') {
          return reply({'id': 1, 'email': 'a@b.com', 'username': 'u'}, 200);
        }
        asked = request.url;
        return reply({
          'board_id': 2,
          'programs': [detailJson(5, 'Uni 5'), detailJson(1, 'Uni 1')],
        }, 200);
      }),
    );
    expect(asked.path, '/boards/2/compare');
    expect(asked.queryParametersAll['program_ids'], ['5', '1']);
  });

  testWidgets('Panel: needs 2, allows 3, dims the rest', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    List<int>? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => chosen = await showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (context) => CompareSheet(board: fourPrograms()),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    FilledButton button() => tester.widget(find.byType(FilledButton));
    expect(find.text('Compare universities'), findsOneWidget);
    expect(find.text('Choose two or three options.'), findsOneWidget);
    expect(button().onPressed, isNull);

    await tester.tap(find.text('Uni 3'));
    await tester.tap(find.text('Uni 1'));
    await tester.pump();
    expect(find.text('Compare (2)'), findsOneWidget);

    await tester.tap(find.text('Uni 4'));
    await tester.pump();
    expect(find.text('Compare (3)'), findsOneWidget);
    // the fourth row is off until one of the three is unticked
    final rest = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Uni 2'),
    );
    expect(rest.enabled, isFalse);

    await tester.tap(find.text('Compare (3)'));
    await tester.pumpAndSettle();
    expect(chosen, [1, 3, 4]); // board order, not tap order
  });

  testWidgets('Compare screen: columns, Life first, then Cost', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await http.runWithClient(
      () async {
        final auth = AuthController(tokens: FakeTokenStorage('good'));
        await auth.restore();
        await tester.pumpWidget(
          withScopes(
            const MaterialApp(
              home: CompareScreen(
                boardId: 2,
                boardName: 'Budget picks',
                programIds: [1, 2],
              ),
            ),
            auth: auth,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('KU Leuven'), findsOneWidget);
        expect(find.text('Warwick'), findsOneWidget);
        // Life is open first
        expect(find.text('Winter'), findsOneWidget);
        expect(find.text('3 °C · 3 mo'), findsNWidgets(2));

        await tester.tap(find.text('Cost'));
        await tester.pumpAndSettle();
        expect(find.text('1000 EUR'), findsOneWidget);
        expect(find.text(noData), findsWidgets); // Warwick tuition and more
      },
      () => MockClient((request) async {
        if (request.url.path == '/auth/me') {
          return reply({'id': 1, 'email': 'a@b.com', 'username': 'u'}, 200);
        }
        return reply({
          'board_id': 2,
          'programs': [
            detailJson(1, 'KU Leuven', tuition: money(1000, 'EUR')),
            detailJson(2, 'Warwick'),
          ],
        }, 200);
      }),
    );
  });
}
