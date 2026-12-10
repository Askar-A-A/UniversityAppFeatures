import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:client/features/auth/auth_api.dart';
import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/auth/auth_models.dart';
import 'package:client/features/auth/email_auth_screen.dart';
import 'package:client/features/auth/profile_button.dart';

import 'fakes.dart';

const userJson = {'id': 1, 'email': 'a@b.com', 'username': 'test_user'};

http.Response reply(Object body, int code) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);

/// A fake server: password "password123" and token "good" are right;
/// email "taken@b.com" is already registered.
final fakeServer = MockClient((request) async {
  final body = request.body.isEmpty
      ? const <String, dynamic>{}
      : jsonDecode(request.body) as Map<String, dynamic>;
  switch (request.url.path) {
    case '/auth/register':
      if (body['email'] == 'taken@b.com') {
        return reply({'detail': 'Email already registered'}, 409);
      }
      return reply({'access_token': 'good', 'user': userJson}, 201);
    case '/auth/login':
      if (body['password'] != 'password123') {
        return reply({'detail': 'Invalid email or password'}, 401);
      }
      return reply({'access_token': 'good', 'user': userJson}, 200);
    case '/auth/me':
      if (request.headers['Authorization'] != 'Bearer good') {
        return reply({'detail': 'Not authenticated'}, 401);
      }
      return reply(userJson, 200);
  }
  return http.Response('not found', 404);
});

/// A server that cannot be reached (no internet).
final offlineServer = MockClient(
  (request) async => throw http.ClientException('No internet'),
);

void main() {
  test('AuthResult from JSON', () {
    final r = AuthResult.fromJson({
      'access_token': 'abc',
      'token_type': 'bearer',
      'user': userJson,
    });
    expect(r.token, 'abc');
    expect(r.user.username, 'test_user');
  });

  test('Form checks match the server rules', () {
    expect(checkEmail('a@b.com'), isNull);
    expect(checkEmail('a@b'), isNotNull);
    expect(checkEmail(''), isNotNull);
    expect(checkUsername('test_user'), isNull);
    expect(checkUsername('ab'), isNotNull);
    expect(checkUsername('bad name!'), isNotNull);
    expect(checkPassword('short', creating: true), isNotNull);
    expect(checkPassword('short', creating: false), isNull);
    expect(checkPassword('password123', creating: true), isNull);
    expect(checkPassword('', creating: false), isNotNull);
  });

  group('AuthController', () {
    test('sign in saves the token, sign out deletes it', () async {
      await http.runWithClient(() async {
        final tokens = FakeTokenStorage();
        final auth = AuthController(tokens: tokens);
        await auth.signIn(email: 'a@b.com', password: 'password123');
        expect(auth.isSignedIn, isTrue);
        expect(auth.user?.username, 'test_user');
        expect(tokens.token, 'good');

        await auth.signOut();
        expect(auth.isSignedIn, isFalse);
        expect(tokens.token, isNull);
      }, () => fakeServer);
    });

    test('wrong password: AuthException, still signed out', () async {
      await http.runWithClient(() async {
        final auth = AuthController(tokens: FakeTokenStorage());
        await expectLater(
          auth.signIn(email: 'a@b.com', password: 'wrong'),
          throwsA(isA<AuthException>()),
        );
        expect(auth.isSignedIn, isFalse);
      }, () => fakeServer);
    });

    test('start with a good saved token: signed in', () async {
      await http.runWithClient(() async {
        final auth = AuthController(tokens: FakeTokenStorage('good'));
        expect(auth.restoring, isTrue);
        await auth.restore();
        expect(auth.restoring, isFalse);
        expect(auth.user?.email, 'a@b.com');
      }, () => fakeServer);
    });

    test('start with a rejected token: signed out, token deleted', () async {
      await http.runWithClient(() async {
        final tokens = FakeTokenStorage('expired');
        final auth = AuthController(tokens: tokens);
        await auth.restore();
        expect(auth.isSignedIn, isFalse);
        expect(tokens.token, isNull);
      }, () => fakeServer);
    });

    test('start offline: the token is kept', () async {
      await http.runWithClient(() async {
        final tokens = FakeTokenStorage('good');
        final auth = AuthController(tokens: tokens);
        await auth.restore();
        expect(auth.isSignedIn, isTrue); // not logged out in the metro
        expect(auth.user, isNull); // but we do not know the name yet
        expect(tokens.token, 'good');
      }, () => offlineServer);
    });
  });

  testWidgets('Guest signs in from the profile button', (tester) async {
    await http.runWithClient(() async {
      final auth = AuthController(tokens: FakeTokenStorage());
      await tester.pumpWidget(
        AuthScope(
          controller: auth,
          child: MaterialApp(
            home: Scaffold(appBar: AppBar(actions: const [ProfileButton()])),
          ),
        ),
      );
      expect(find.byIcon(Icons.person_outline), findsOneWidget);

      await tester.tap(find.byType(ProfileButton));
      await tester.pumpAndSettle();
      expect(find.text('Unlock your PLGRM'), findsOneWidget);

      await tester.tap(find.text('Sign in with email'));
      await tester.pumpAndSettle();

      // Empty form: errors from the checks, no request.
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pump();
      expect(find.text('Enter your email'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Invalid email or password'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      // Both screens closed, the icon shows a signed-in user.
      expect(find.text('Unlock your PLGRM'), findsNothing);
      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(auth.user?.username, 'test_user');

      await tester.tap(find.byType(ProfileButton));
      await tester.pumpAndSettle();
      expect(find.text('@test_user'), findsOneWidget);
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(auth.isSignedIn, isFalse);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
    }, () => fakeServer);
  });
}
