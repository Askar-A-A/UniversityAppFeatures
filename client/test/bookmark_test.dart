import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/bookmark_button.dart';

import 'fakes.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response reply(String body, int code) =>
    http.Response(body, code, headers: {'content-type': 'application/json'});

const userJson = '{"id":1,"email":"a@b.com","username":"test_user"}';
const savedJson =
    '{"id":1,"name":"Saved","is_system":true,"item_count":1,'
    '"covers":[],"role":"owner"}';

void main() {
  late List<String> calls;

  /// A server where program 7 starts not saved; it is also on
  /// "Budget picks" once saved (like the stub answers).
  late bool saved;
  late MockClient server;

  setUp(() {
    calls = [];
    saved = false;
    server = MockClient((request) async {
      final call = '${request.method} ${request.url.path}';
      calls.add(call);
      if (call == 'POST /auth/login') {
        return reply('{"access_token":"good","user":$userJson}', 200);
      }
      if (request.headers['Authorization'] != 'Bearer good') {
        return reply('{"detail":"Not authenticated"}', 401);
      }
      switch (call) {
        case 'GET /auth/me':
          return reply(userJson, 200);
        case 'PUT /saved/7':
          saved = true;
          return reply(savedJson, 200);
        case 'DELETE /saved/7':
          saved = false;
          return reply(savedJson, 200);
        case 'GET /programs/7/boards':
          return reply(saved ? fixture('program_boards.json') : '[]', 200);
        case 'GET /saved/ids':
          return reply(saved ? '[3, 7]' : '[3]', 200);
      }
      return reply('{"detail":"unexpected"}', 500);
    });
  });

  Widget screen(AuthController auth, {int buttons = 1}) => withScopes(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          actions: [
            for (var i = 0; i < buttons; i++)
              const BookmarkButton(programId: 7),
          ],
        ),
      ),
    ),
    auth: auth,
  );

  testWidgets('Save, then remove with a list of the affected boards', (
    tester,
  ) async {
    await http.runWithClient(() async {
      final auth = AuthController(tokens: FakeTokenStorage('good'));
      await auth.restore();
      await tester.pumpWidget(screen(auth));
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);

      await tester.tap(find.byType(BookmarkButton));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget); // SnackBar
      expect(calls.last, 'PUT /saved/7');

      await tester.tap(find.byType(BookmarkButton));
      await tester.pumpAndSettle();
      expect(find.text('Remove from Saved?'), findsOneWidget);
      expect(find.textContaining('Budget picks'), findsOneWidget);

      await tester.tap(find.text('Cancel')); // nothing changes
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.bookmark), findsOneWidget);

      await tester.tap(find.byType(BookmarkButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      expect(calls.last, 'DELETE /saved/7');
    }, () => server);
  });

  testWidgets('A guest signs in and the save finishes by itself', (
    tester,
  ) async {
    await http.runWithClient(() async {
      final auth = AuthController(tokens: FakeTokenStorage());
      await auth.restore();
      await tester.pumpWidget(screen(auth));

      await tester.tap(find.byType(BookmarkButton));
      await tester.pumpAndSettle();
      expect(find.text('Unlock your PLGRM'), findsOneWidget);

      await tester.tap(find.text('Sign in with email'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      // Back on the same screen, saved exactly once.
      expect(find.text('Unlock your PLGRM'), findsNothing);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(calls.where((c) => c == 'PUT /saved/7'), hasLength(1));
    }, () => server);
  });

  testWidgets('A guest who cancels stays on the card, nothing saved', (
    tester,
  ) async {
    await http.runWithClient(() async {
      final auth = AuthController(tokens: FakeTokenStorage());
      await auth.restore();
      await tester.pumpWidget(screen(auth));

      await tester.tap(find.byType(BookmarkButton));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      expect(calls, isEmpty);
    }, () => server);
  });

  testWidgets('All saved ids come with one request, cleared on sign-out', (
    tester,
  ) async {
    saved = true;
    await http.runWithClient(() async {
      final auth = AuthController(tokens: FakeTokenStorage('good'));
      await auth.restore();
      // three cards of the same program, like a catalog page
      await tester.pumpWidget(screen(auth, buttons: 3));
      await tester.pumpAndSettle();

      expect(calls.where((c) => c == 'GET /saved/ids'), hasLength(1));
      expect(find.byIcon(Icons.bookmark), findsNWidgets(3));

      await auth.signOut(); // another user must not see it
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.bookmark_border), findsNWidgets(3));
    }, () => server);
  });
}
