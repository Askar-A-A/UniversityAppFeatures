import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/board_screen.dart';

import 'fakes.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response reply(Object body, int code) => http.Response(
  body is String ? body : jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);

/// "Budget picks" (id 2): owner test_user (id 1), member alice (id 2),
/// Warwick (id 1) with alice's note and KU Leuven (id 2). No photos, so
/// tests do not load images.
Map<String, dynamic> board({
  String role = 'owner',
  int items = 2,
  List<Map<String, Object>>? members,
}) {
  final json = jsonDecode(fixture('board_2.json')) as Map<String, dynamic>;
  json['covers'] = <String>[];
  json['role'] = role;
  final list = (json['items'] as List).take(items).toList();
  for (final item in list) {
    ((item as Map)['program'] as Map)['photos'] = <String>[];
  }
  json['items'] = list;
  json['item_count'] = list.length;
  if (members != null) json['members'] = members;
  return json;
}

void main() {
  late List<String> calls;
  late Map<String, dynamic> current;

  MockClient server() => MockClient((request) async {
    final call = '${request.method} ${request.url.path}';
    calls.add(call);
    switch (call) {
      case 'GET /auth/me':
        return reply('{"id":1,"email":"a@b.com","username":"test_user"}', 200);
      case 'GET /boards/2':
        return reply(current, 200);
      case 'DELETE /boards/2/items/1':
        // like the real server: only KU Leuven is left, count 1
        return reply(
          board(items: 2)
            ..['items'] = [(current['items'] as List)[1]]
            ..['item_count'] = 1,
          200,
        );
      case 'POST /boards/2/items/2/notes':
        final text = (jsonDecode(request.body) as Map)['text'];
        return reply({
          'id': 50,
          'author': {'id': 1, 'username': 'test_user'},
          'text': text,
          'created_at': '2026-12-18T10:00:00Z',
        }, 201);
      case 'DELETE /boards/2/items/1/notes/1':
        return http.Response('', 204);
      case 'GET /users/search':
        return reply([
          {'id': 2, 'username': 'alice'},
          {'id': 3, 'username': 'alex'},
        ], 200);
      case 'POST /boards/2/members':
        return reply(
          board(
            members: [
              {'id': 3, 'username': 'alex'},
              {'id': 2, 'username': 'alice'},
            ],
          ),
          200,
        );
    }
    return reply({'detail': 'unexpected $call'}, 500);
  });

  setUp(() {
    calls = [];
    current = board();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthController(tokens: FakeTokenStorage('good'));
    await auth.restore();
    await tester.pumpWidget(
      withScopes(
        const MaterialApp(home: BoardScreen(boardId: 2, title: 'Budget picks')),
        auth: auth,
      ),
    );
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String label) =>
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label))
          .onPressed !=
      null;

  testWidgets('Owner sees programs, notes and every action', (tester) async {
    await http.runWithClient(() async {
      await open(tester);
      expect(find.text('2 items'), findsOneWidget);
      expect(find.text('With @test_user, @alice'), findsOneWidget);
      expect(find.text('University of Warwick'), findsOneWidget);
      expect(find.text('Check the entry requirements'), findsOneWidget);
      // the owner may delete anyone's note
      expect(find.byTooltip('Delete note'), findsOneWidget);
      for (final label in ['Invite', 'Share', 'Compare', 'Create PDF']) {
        expect(enabled(tester, label), isTrue, reason: label);
      }
    }, server);
  });

  testWidgets('Empty board: first-choice message, actions off', (tester) async {
    current = board(items: 0);
    await http.runWithClient(() async {
      await open(tester);
      expect(find.text('Save your first choice'), findsOneWidget);
      expect(find.text('Explore universities'), findsOneWidget);
      expect(enabled(tester, 'Invite'), isTrue);
      expect(enabled(tester, 'Share'), isFalse);
      expect(enabled(tester, 'Compare'), isFalse);
      expect(enabled(tester, 'Create PDF'), isFalse);
    }, server);
  });

  testWidgets('One program: Share and PDF on, Compare needs two', (
    tester,
  ) async {
    current = board(items: 1);
    await http.runWithClient(() async {
      await open(tester);
      expect(enabled(tester, 'Share'), isTrue);
      expect(enabled(tester, 'Create PDF'), isTrue);
      expect(enabled(tester, 'Compare'), isFalse);
    }, server);
  });

  testWidgets('Remove a program, add and delete notes', (tester) async {
    await http.runWithClient(() async {
      await open(tester);

      // add a note under KU Leuven (the second card)
      await tester.tap(find.text('Add note').last);
      await tester.pumpAndSettle();
      final add = find.widgetWithText(FilledButton, 'Add');
      expect(tester.widget<FilledButton>(add).onPressed, isNull); // empty
      await tester.enterText(find.byType(TextField), 'Cheaper housing');
      await tester.pump();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('Cheaper housing'), findsOneWidget);
      expect(calls, contains('POST /boards/2/items/2/notes'));

      // delete alice's note on Warwick
      await tester.tap(find.byTooltip('Delete note').first);
      await tester.pumpAndSettle();
      expect(find.text('Check the entry requirements'), findsNothing);

      // remove Warwick from the board
      await tester.tap(find.byTooltip('Remove from board').first);
      await tester.pumpAndSettle();
      expect(find.text('University of Warwick'), findsNothing);
      expect(find.text('1 item'), findsOneWidget);
    }, server);
  });

  testWidgets('A member: no Invite, only Leave, only own notes', (
    tester,
  ) async {
    current = board(role: 'member');
    await http.runWithClient(() async {
      await open(tester);
      expect(find.widgetWithText(OutlinedButton, 'Invite'), findsNothing);
      expect(find.byTooltip('Delete note'), findsNothing); // alice's note
      // only the owner adds and removes programs (the server answers 403)
      expect(find.byTooltip('Remove from board'), findsNothing);
      expect(find.text('Add note'), findsNWidgets(2)); // notes are allowed

      await tester.tap(find.byTooltip('Board menu'));
      await tester.pumpAndSettle();
      expect(find.text('Leave board'), findsOneWidget);
      expect(find.text('Rename'), findsNothing);
    }, server);
  });

  testWidgets('Invite finds people and adds them', (tester) async {
    await http.runWithClient(() async {
      await open(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Invite'));
      await tester.pumpAndSettle();

      // one letter: no request, just a hint (the server needs 2)
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Type at least 2 letters.'), findsOneWidget);
      expect(calls, isNot(contains('GET /users/search')));

      await tester.enterText(find.byType(TextField), 'al');
      await tester.pump(const Duration(milliseconds: 500)); // the pause
      await tester.pumpAndSettle();
      expect(calls.where((c) => c == 'GET /users/search'), hasLength(1));
      expect(find.text('On the board'), findsOneWidget); // alice

      await tester.tap(find.widgetWithText(FilledButton, 'Invite'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /boards/2/members'));
      expect(find.text('On the board'), findsNWidgets(2));

      // the board behind shows the new member too
      await tester.tapAt(const Offset(10, 10)); // close the sheet
      await tester.pumpAndSettle();
      expect(find.text('With @test_user, @alex, @alice'), findsOneWidget);
    }, server);
  });

  test('Search inside a board and the Share text', () {
    final detail = BoardDetail.fromJson(board());
    expect(filterItems(detail.items, 'leuv'), hasLength(1));
    expect(filterItems(detail.items, 'COVENTRY'), hasLength(1)); // city
    expect(filterItems(detail.items, ''), hasLength(2));
    expect(filterItems(detail.items, 'oxford'), isEmpty);
    expect(
      boardShareText(detail),
      'My PLGRM board "Budget picks":\n'
      '• University of Warwick — Economics, Coventry\n'
      '• KU Leuven — Business Economics, Leuven',
    );
  });
}
