import 'dart:convert'; // jsonEncode

import 'package:http/http.dart' as http;
import 'package:client/core/http_helpers.dart';
import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/catalog/catalog_api.dart' show baseUrl;
import 'package:client/features/catalog/program_detail.dart';

/// A boards problem the user should see ("Board not found"...).
class BoardsException implements Exception {
  const BoardsException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The server no longer accepts the token. The user is already signed out
/// when this is thrown; the screen only has to close or show "Sign in".
class SignedOutException implements Exception {
  const SignedOutException();

  @override
  String toString() => 'Please sign in again';
}

/// All boards requests (see /docs, section "boards"). Every request
/// carries the token of [auth]; a 401 answer signs the user out.
class BoardsApi {
  BoardsApi(this._auth);

  final AuthController _auth;

  // ---------- My boards ----------

  /// GET /boards: Saved apart from the other boards.
  Future<Boards> fetchBoards() async =>
      Boards.fromJson(await _send('GET', '/boards'));

  /// POST /boards. The name must not be blank.
  Future<BoardSummary> createBoard(String name) async => BoardSummary.fromJson(
    await _send('POST', '/boards', body: {'name': name}, ok: 201),
  );

  // ---------- Bookmark (Saved) ----------

  /// PUT /saved/{id}: bookmark a program. Returns the updated Saved.
  Future<BoardSummary> save(int programId) async =>
      BoardSummary.fromJson(await _send('PUT', '/saved/$programId'));

  /// DELETE /saved/{id}: remove the bookmark. Returns the updated Saved.
  Future<BoardSummary> unsave(int programId) async =>
      BoardSummary.fromJson(await _send('DELETE', '/saved/$programId'));

  /// GET /saved/ids: every bookmarked program in one request.
  Future<Set<int>> savedIds() async => {
    for (final id in await _send('GET', '/saved/ids') as List) id as int,
  };

  /// GET /programs/{id}/boards: where this program is saved.
  /// Empty = not saved anywhere.
  Future<List<BoardRef>> boardsWithProgram(int programId) async => [
    for (final r in await _send('GET', '/programs/$programId/boards') as List)
      BoardRef.fromJson(r as Map<String, dynamic>),
  ];

  // ---------- One board ----------

  Future<BoardDetail> fetchBoard(int boardId) async =>
      BoardDetail.fromJson(await _send('GET', '/boards/$boardId'));

  /// PATCH /boards/{id}. Not for Saved.
  Future<BoardSummary> renameBoard(int boardId, String name) async =>
      BoardSummary.fromJson(
        await _send('PATCH', '/boards/$boardId', body: {'name': name}),
      );

  /// DELETE /boards/{id}. Its programs stay in Saved. Not for Saved.
  Future<void> deleteBoard(int boardId) =>
      _send('DELETE', '/boards/$boardId', ok: 204);

  // ---------- Programs on a board ----------

  /// Adding to a board also adds the program to Saved (server side).
  Future<BoardDetail> addItem(int boardId, int programId) async =>
      BoardDetail.fromJson(
        await _send(
          'POST',
          '/boards/$boardId/items',
          body: {'program_id': programId},
        ),
      );

  /// Removes the program from this board only; it stays in Saved.
  Future<BoardDetail> removeItem(int boardId, int programId) async =>
      BoardDetail.fromJson(
        await _send('DELETE', '/boards/$boardId/items/$programId'),
      );

  /// Empties the board; the board itself stays.
  Future<BoardDetail> clearBoard(int boardId) async =>
      BoardDetail.fromJson(await _send('DELETE', '/boards/$boardId/items'));

  // ---------- Notes ----------

  Future<Note> addNote(int boardId, int programId, String text) async =>
      Note.fromJson(
        await _send(
          'POST',
          '/boards/$boardId/items/$programId/notes',
          body: {'text': text},
          ok: 201,
        ),
      );

  Future<void> deleteNote(int boardId, int programId, int noteId) => _send(
    'DELETE',
    '/boards/$boardId/items/$programId/notes/$noteId',
    ok: 204,
  );

  // ---------- Members ----------

  /// GET /users/search?q=...: people to invite, by username.
  Future<List<Member>> searchUsers(String query) async => [
    for (final m
        in await _send('GET', '/users/search', query: {'q': query}) as List)
      Member.fromJson(m as Map<String, dynamic>),
  ];

  Future<BoardDetail> inviteMember(int boardId, String username) async =>
      BoardDetail.fromJson(
        await _send(
          'POST',
          '/boards/$boardId/members',
          body: {'username': username},
        ),
      );

  Future<void> removeMember(int boardId, int memberId) =>
      _send('DELETE', '/boards/$boardId/members/$memberId', ok: 204);

  // ---------- Compare ----------

  /// GET /boards/{id}/compare: full cards of 2–3 programs of this board,
  /// in the same order as [programIds] (the columns keep their place).
  Future<List<ProgramDetail>> compare(int boardId, List<int> programIds) async {
    final json = await _send(
      'GET',
      '/boards/$boardId/compare',
      // ?program_ids=1&program_ids=2: a list makes the key repeat
      query: {
        'program_ids': [for (final id in programIds) '$id'],
      },
    );
    return [
      for (final p in (json as Map<String, dynamic>)['programs'] as List)
        ProgramDetail.fromJson(p as Map<String, dynamic>),
    ];
  }

  // ---------- One place for every request ----------

  /// Sends a request with the token and returns the JSON answer
  /// (null for 204 "No Content"). [ok] is the expected success code.
  /// A [query] value is a String or a list of Strings.
  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object>? query,
    int ok = 200,
  }) async {
    final token = _auth.token;
    if (token == null) throw const SignedOutException();

    final request = http.Request(
      method,
      Uri.parse('$baseUrl$path').replace(queryParameters: query),
    );
    request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    // http.Client() inside http.runWithClient is the fake one in tests.
    final client = http.Client();
    final http.Response response;
    try {
      response = await http.Response.fromStream(await client.send(request));
    } finally {
      client.close();
    }

    if (response.statusCode == 401) {
      await _auth.signOut(); // the token expired: sign out everywhere
      throw const SignedOutException();
    }
    if (response.statusCode != ok) {
      throw BoardsException(serverMessage(response));
    }
    return ok == 204 ? null : decodeJson(response);
  }
}
