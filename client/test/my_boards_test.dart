import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/my_boards_screen.dart';

import 'fakes.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response reply(String body, int code) =>
    http.Response(body, code, headers: {'content-type': 'application/json'});

/// The boards fixture without photos, so tests do not load images.
Map<String, dynamic> boardsJson({bool emptySaved = false}) {
  final json = jsonDecode(fixture('boards.json')) as Map<String, dynamic>;
  for (final b in [json['saved'], ...json['boards'] as List]) {
    (b as Map)['covers'] = <String>[];
  }
  if (emptySaved) (json['saved'] as Map)['item_count'] = 0;
  return json;
}

Map<String, dynamic> summary(int id, String name, {int count = 0}) => {
  'id': id,
  'name': name,
  'is_system': false,
  'item_count': count,
  'covers': <String>[],
  'role': 'owner',
};

void main() {
  late List<String> calls;

  MockClient server({bool emptySaved = false}) => MockClient((request) async {
    final call = '${request.method} ${request.url.path}';
    calls.add(call);
    final body = request.body.isEmpty
        ? const {}
        : jsonDecode(request.body) as Map;
    switch (call) {
      case 'GET /auth/me':
        return reply('{"id":1,"email":"a@b.com","username":"test_user"}', 200);
      case 'GET /boards':
        return reply(jsonEncode(boardsJson(emptySaved: emptySaved)), 200);
      case 'POST /boards':
        return reply(jsonEncode(summary(99, body['name'] as String)), 201);
      case 'PATCH /boards/2':
        return reply(
          jsonEncode(summary(2, body['name'] as String, count: 2)),
          200,
        );
      case 'DELETE /boards/2/items':
        final empty = jsonDecode(fixture('board_empty.json')) as Map;
        return reply(
          jsonEncode({...empty, 'id': 2, 'name': 'Budget picks'}),
          200,
        );
      case 'DELETE /boards/3':
        return http.Response('', 204);
    }
    return reply('{"detail":"unexpected $call"}', 500);
  });

  Future<void> open(WidgetTester tester) async {
    // A tall phone-like screen, so the whole grid fits.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthController(tokens: FakeTokenStorage('good'));
    await auth.restore();
    await tester.pumpWidget(
      withScopes(const MaterialApp(home: MyBoardsScreen()), auth: auth),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => calls = []);

  testWidgets('Saved block and the grid of boards', (tester) async {
    await http.runWithClient(() => open(tester), server);

    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('3 items'), findsOneWidget);
    expect(find.text('Budget picks'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget); // "Empty board"
    expect(find.text('1 item · shared'), findsOneWidget);
    // Own boards have a menu, the shared one has not: 3 of 4.
    expect(find.byIcon(Icons.more_horiz), findsNWidgets(3));
  });

  testWidgets('Empty Saved: explanation and Explore universities', (
    tester,
  ) async {
    await http.runWithClient(
      () => open(tester),
      () => server(emptySaved: true),
    );
    expect(find.text('0 items'), findsNWidgets(2));
    expect(find.text('Explore universities'), findsOneWidget);
  });

  testWidgets('Create, rename, clear and delete', (tester) async {
    await http.runWithClient(() async {
      await open(tester);

      await tester.tap(find.byTooltip('New board'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Dream list');
      await tester.pump(); // let the button see the new text
      await tester.tap(find.text('Create board'));
      await tester.pumpAndSettle();
      expect(find.text('Dream list'), findsOneWidget);

      Future<void> menu(String board, String item) async {
        final tile = find.ancestor(
          of: find.text(board),
          matching: find.byType(Card),
        );
        await tester.tap(
          find.descendant(of: tile, matching: find.byIcon(Icons.more_horiz)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(item));
        await tester.pumpAndSettle();
      }

      await menu('Budget picks', 'Rename');
      expect(find.text('Rename board'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Cheap ones');
      await tester.pump(); // let the button see the new text
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Cheap ones'), findsOneWidget);
      expect(find.text('Budget picks'), findsNothing);

      await menu('Cheap ones', 'Clear board');
      expect(find.textContaining('stay in Saved'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(calls, contains('DELETE /boards/2/items'));

      await menu('For parents', 'Delete board');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('For parents'), findsNothing);

      expect(
        calls,
        containsAllInOrder([
          'POST /boards',
          'PATCH /boards/2',
          'DELETE /boards/2/items',
          'DELETE /boards/3',
        ]),
      );
    }, server);
  });

  testWidgets('Cancel changes nothing', (tester) async {
    await http.runWithClient(() async {
      await open(tester);
      final tile = find.ancestor(
        of: find.text('For parents'),
        matching: find.byType(Card),
      );
      await tester.tap(
        find.descendant(of: tile, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete board'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('For parents'), findsOneWidget);
      expect(calls, isNot(contains('DELETE /boards/3')));
    }, server);
  });
}
