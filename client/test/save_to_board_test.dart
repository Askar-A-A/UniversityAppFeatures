import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/bookmark_button.dart';
import 'package:client/features/boards/new_board_dialog.dart';
import 'package:client/features/boards/save_to_board_sheet.dart';

import 'fakes.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response reply(String body, int code) =>
    http.Response(body, code, headers: {'content-type': 'application/json'});

void main() {
  late List<String> calls;
  late MockClient server;

  setUp(() {
    calls = [];
    server = MockClient((request) async {
      final call = '${request.method} ${request.url.path}';
      calls.add(call);
      switch (call) {
        case 'GET /auth/me':
          return reply(
            '{"id":1,"email":"a@b.com","username":"test_user"}',
            200,
          );
        case 'GET /boards':
          return reply(fixture('boards.json'), 200);
        // program 7 is already on Saved and "Budget picks" (id 2)
        case 'GET /programs/7/boards':
          return reply(fixture('program_boards.json'), 200);
        case 'POST /boards':
          final name = (jsonDecode(request.body) as Map)['name'];
          return reply(
            jsonEncode({
              'id': 99,
              'name': name,
              'is_system': false,
              'item_count': 0,
              'covers': <String>[],
              'role': 'owner',
            }),
            201,
          );
        case 'POST /boards/3/items' || 'POST /boards/99/items':
          return reply(fixture('board_2.json'), 200);
        case 'POST /boards/4/items':
          return reply('{"detail":"Board not found"}', 404);
      }
      return reply('{"detail":"unexpected $call"}', 500);
    });
  });

  Future<void> openSheet(WidgetTester tester) async {
    final auth = AuthController(tokens: FakeTokenStorage('good'));
    await auth.restore();
    await tester.pumpWidget(
      withScopes(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(actions: const [BookmarkButton(programId: 7)]),
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => saveToBoard(context, 7),
                child: const Text('Save to board'),
              ),
            ),
          ),
        ),
        auth: auth,
      ),
    );
    await tester.tap(find.text('Save to board'));
    await tester.pumpAndSettle();
  }

  testWidgets('Pick a board: the program is added, bookmark filled', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await openSheet(tester);

      expect(find.text('For parents'), findsOneWidget);
      // someone else's board: only its owner may add programs
      expect(find.text('Shared with me'), findsNothing);
      // Already on "Budget picks": ticked and not tappable.
      expect(find.textContaining('already here'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      await tester.tap(find.text('Budget picks'));
      await tester.pumpAndSettle();
      expect(calls, isNot(contains('POST /boards/2/items')));

      await tester.tap(find.text('For parents'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /boards/3/items'));
      expect(find.text('Saved to For parents'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsOneWidget); // also in Saved
    }, () => server);
  });

  testWidgets('New board: Create is off while blank, then adds at once', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await openSheet(tester);

      await tester.tap(find.text('New board'));
      await tester.pumpAndSettle();
      expect(find.byType(NewBoardDialog), findsOneWidget);

      FilledButton create() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Create board'),
      );
      expect(create().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(create().onPressed, isNull); // only spaces

      await tester.enterText(find.byType(TextField), '  Dream list ');
      await tester.pump();
      await tester.tap(find.text('Create board'));
      await tester.pumpAndSettle();

      expect(
        calls,
        containsAllInOrder(['POST /boards', 'POST /boards/99/items']),
      );
      expect(find.text('Saved to Dream list'), findsOneWidget);
    }, () => server);
  });

  testWidgets('An error stays inside the sheet', (tester) async {
    await http.runWithClient(() async {
      await openSheet(tester);
      await tester.tap(find.text('Empty board')); // the server answers 404
      await tester.pumpAndSettle();
      expect(find.text('Board not found'), findsOneWidget);
      expect(find.text('Save to board'), findsWidgets); // sheet still open
    }, () => server);
  });
}
