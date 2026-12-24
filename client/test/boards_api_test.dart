import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/boards_api.dart';

import 'fakes.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response reply(String body, int code) =>
    http.Response(body, code, headers: {'content-type': 'application/json'});

/// Signs in "test_user" with token "good" (no server needed).
Future<AuthController> signedIn() async {
  final auth = AuthController(tokens: FakeTokenStorage('good'));
  await http.runWithClient(
    auth.restore,
    () => MockClient(
      (_) async =>
          reply('{"id":1,"email":"a@b.com","username":"test_user"}', 200),
    ),
  );
  return auth;
}

void main() {
  /// Every request the fake server got: "METHOD /path" and its JSON body.
  final calls = <String>[];
  final bodies = <Object?>[];

  final fakeServer = MockClient((request) async {
    if (request.headers['Authorization'] != 'Bearer good') {
      return reply('{"detail":"Not authenticated"}', 401);
    }
    final call = '${request.method} ${request.url.path}';
    calls.add(call);
    bodies.add(request.body.isEmpty ? null : jsonDecode(request.body));
    final summary = jsonEncode(
      (jsonDecode(fixture('boards.json')) as Map)['saved'],
    );
    return switch (call) {
      'GET /boards' => reply(fixture('boards.json'), 200),
      'POST /boards' => () {
        final name = (jsonDecode(request.body) as Map)['name'] as String;
        if (name.trim().isEmpty) {
          return reply('{"detail":[{"loc":["body","name"]}]}', 422);
        }
        return reply(summary, 201);
      }(),
      'PUT /saved/7' || 'DELETE /saved/7' => reply(summary, 200),
      'GET /programs/1/boards' => reply(fixture('program_boards.json'), 200),
      'GET /saved/ids' => reply('[1, 2, 7]', 200),
      'GET /boards/2' ||
      'POST /boards/2/items' ||
      'DELETE /boards/2/items/1' => reply(fixture('board_2.json'), 200),
      'DELETE /boards/2/items' => reply(fixture('board_empty.json'), 200),
      'DELETE /boards/3' ||
      'DELETE /boards/2/members/5' => http.Response('', 204),
      'GET /boards/404' => reply('{"detail":"Board not found"}', 404),
      _ => reply('{"detail":"unexpected $call"}', 500),
    };
  });

  setUp(() {
    calls.clear();
    bodies.clear();
  });

  test('Requests go to the right address with the token', () async {
    final auth = await signedIn();
    final api = BoardsApi(auth);

    await http.runWithClient(() async {
      expect((await api.fetchBoards()).saved.name, 'Saved');
      expect((await api.save(7)).isSystem, isTrue);
      await api.unsave(7);
      expect((await api.boardsWithProgram(1)).map((b) => b.name), [
        'Saved',
        'Budget picks',
      ]);
      expect(await api.savedIds(), {1, 2, 7});
      expect((await api.fetchBoard(2)).items, hasLength(2));
      await api.addItem(2, 1);
      await api.removeItem(2, 1);
      expect((await api.clearBoard(2)).items, isEmpty);
      await api.deleteBoard(3); // 204, no body
      await api.removeMember(2, 5);
      await api.createBoard('Dream list');
    }, () => fakeServer);

    expect(calls, [
      'GET /boards',
      'PUT /saved/7',
      'DELETE /saved/7',
      'GET /programs/1/boards',
      'GET /saved/ids',
      'GET /boards/2',
      'POST /boards/2/items',
      'DELETE /boards/2/items/1',
      'DELETE /boards/2/items',
      'DELETE /boards/3',
      'DELETE /boards/2/members/5',
      'POST /boards',
    ]);
    expect(bodies[6], {'program_id': 1});
    expect(bodies.last, {'name': 'Dream list'});
  });

  test('Server errors become readable messages', () async {
    final api = BoardsApi(await signedIn());
    await http.runWithClient(() async {
      await expectLater(
        api.fetchBoard(404),
        throwsA(
          isA<BoardsException>().having((e) => '$e', 'text', 'Board not found'),
        ),
      );
      await expectLater(
        api.createBoard('   '),
        throwsA(
          isA<BoardsException>().having(
            (e) => '$e',
            'text',
            'Please check the fields',
          ),
        ),
      );
    }, () => fakeServer);
  });

  test('An expired token signs the user out', () async {
    final tokens = FakeTokenStorage('good');
    final auth = AuthController(tokens: tokens);
    await http.runWithClient(
      auth.restore,
      () => MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(auth.isSignedIn, isTrue);

    final api = BoardsApi(auth);
    await http.runWithClient(() async {
      await expectLater(api.fetchBoards(), throwsA(isA<SignedOutException>()));
    }, () => MockClient((_) async => reply('{"detail":"expired"}', 401)));

    expect(auth.isSignedIn, isFalse);
    expect(tokens.token, isNull);
  });

  test('A guest gets SignedOutException without any request', () async {
    final api = BoardsApi(AuthController(tokens: FakeTokenStorage()));
    await http.runWithClient(() async {
      await expectLater(api.fetchBoards(), throwsA(isA<SignedOutException>()));
    }, () => fakeServer);
    expect(calls, isEmpty);
  });
}
