import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:client/features/boards/board_models.dart';

/// Real answers of the boards stub server, saved in test/fixtures.
dynamic fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync());

void main() {
  test('My boards: Saved apart from the other boards', () {
    final boards = Boards.fromJson(fixture('boards.json'));

    expect(boards.saved.name, 'Saved');
    expect(boards.saved.isSystem, isTrue);
    expect(boards.saved.itemCount, 3);
    expect(boards.saved.covers, hasLength(3));

    expect(boards.boards.map((b) => b.name), [
      'Budget picks',
      'For parents',
      'Empty board',
      'Shared with me',
    ]);
    expect(boards.boards.first.isOwner, isTrue);
    expect(boards.boards.last.role, BoardRole.member);
  });

  test('An opened board with items, a member and a note', () {
    final board = BoardDetail.fromJson(fixture('board_2.json'));

    expect(board.name, 'Budget picks');
    expect(board.members.single.username, 'alice');
    expect(board.items, hasLength(2));
    expect(board.canCompare, isTrue);

    final first = board.items.first;
    expect(first.program.university.name, 'University of Warwick');
    expect(first.program.costPerYear?.currency, 'GBP');
    expect(first.addedAt.isUtc, isTrue);

    final note = first.notes.single;
    expect(note.author.username, 'alice');
    expect(note.text, 'Check the entry requirements');
    expect(note.createdAt, DateTime.utc(2026, 12, 15, 10));
  });

  test('An empty board', () {
    final board = BoardDetail.fromJson(fixture('board_empty.json'));
    expect(board.items, isEmpty);
    expect(board.covers, isEmpty);
    expect(board.canCompare, isFalse);
  });

  test('Boards that hold a program', () {
    final refs = [
      for (final r in fixture('program_boards.json') as List)
        BoardRef.fromJson(r as Map<String, dynamic>),
    ];
    expect(refs.map((r) => r.name), ['Saved', 'Budget picks']);
    expect(refs.first.isSystem, isTrue);
  });
}
