import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/catalog/catalog_query.dart';
import 'package:client/features/catalog/catalog_screen.dart';
import 'package:client/features/catalog/filters_sheet.dart';
import 'package:client/features/catalog/program.dart';

import 'fakes.dart';

/// One program as GET /programs sends it.
Map<String, dynamic> programJson(int id) => {
  'id': id,
  'program_name': 'Program $id',
  'degree': 'BSc',
  'university': {'id': id, 'name': 'University $id'},
  'country': {'code': 'BE', 'name': 'Belgium'},
  'city': 'Leuven',
  'field': {'id': 'economics', 'name': 'Economics'},
  'photos': <String>[],
  'qs': null,
  'vibe': {'title': 'In Bruges', 'imdb_url': null},
  'mode': 'balanced',
  'cost_per_year': {'amount': 13800, 'currency': 'EUR'},
};

void main() {
  test('Query parameters for GET /programs', () {
    expect(const CatalogQuery().toQueryParameters(), isEmpty);

    const query = CatalogQuery(
      countryCodes: ['BE', 'GB'],
      mode: 'smooth',
      costMax: 20000,
      costType: CostType.tuition,
      ielts: 6.5,
      sat: 1300,
      sort: SortOption.cheapest,
    );
    expect(query.toQueryParameters(offset: 20), {
      'country': ['BE', 'GB'],
      'mode': 'smooth',
      'cost_max': '20000',
      'cost_type': 'tuition',
      'ielts': '6.5',
      'sat': '1300',
      'sort': 'cost_asc',
      'offset': '20',
    });
    expect(query.activeFilters, 4);

    final reset = query.withoutFilters();
    expect(reset.activeFilters, 0);
    expect(reset.countryCodes, ['BE', 'GB']); // search stays
    expect(reset.sort, SortOption.cheapest); // order stays
    expect(query.withSort(null).sort, isNull);
    expect(query.withSearch(fieldIds: ['law']).mode, 'smooth');
  });

  test('Filter input checks', () {
    expect(checkIelts(''), isNull);
    expect(checkIelts('6.5'), isNull);
    expect(checkIelts('6,5'), isNull);
    expect(checkIelts('6.3'), isNotNull);
    expect(checkIelts('10'), isNotNull);
    expect(checkWholeNumber('1300', min: 400, max: 1600), isNull);
    expect(checkWholeNumber('200', min: 400, max: 1600), isNotNull);
    expect(checkWholeNumber('12.5', min: 0), isNotNull);
  });

  test('Program from the list JSON', () {
    final p = Program.fromJson(programJson(7));
    expect(p.city, 'Leuven');
    expect(p.countryName, 'Belgium');
    expect(p.vibe?.title, 'In Bruges');
    expect(p.mode, 'balanced');
    expect(p.photos, isEmpty);
  });

  testWidgets('Catalog loads the next page while swiping', (tester) async {
    // A fake server with 25 programs, 20 per page.
    final offsets = <String?>[];
    final client = MockClient((request) async {
      final offsetText = request.url.queryParameters['offset'];
      offsets.add(offsetText);
      final offset = int.parse(offsetText ?? '0');
      final end = offset + 20 > 25 ? 25 : offset + 20;
      return http.Response(
        jsonEncode({
          'total_programs': 25,
          'total_universities': 25,
          'limit': 20,
          'offset': offset,
          'items': [for (var id = offset + 1; id <= end; id++) programJson(id)],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        AuthScope(
          controller: AuthController(tokens: FakeTokenStorage()),
          child: const MaterialApp(home: CatalogScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('25 options · 25 universities'), findsOneWidget);
      expect(find.text('University 1'), findsOneWidget);
      expect(offsets, [null]); // only the first page so far

      // Swipe up card by card until card 21 (from the second page) shows.
      for (var i = 0; i < 20; i++) {
        await tester.fling(find.byType(PageView), const Offset(0, -150), 1000);
        await tester.pumpAndSettle();
      }
      expect(offsets, [null, '20']);
      expect(find.text('University 21'), findsOneWidget);
    }, () => client);
  });
}
