import 'package:client/features/catalog/program.dart';

/// Another user as boards show them: an owner, a member, a note's author.
class Member {
  const Member({required this.id, required this.username});

  final int id;
  final String username;

  factory Member.fromJson(Map<String, dynamic> json) {
    return Member(id: json['id'] as int, username: json['username'] as String);
  }
}

/// A comment under a program on a board, seen by all its members.
class Note {
  const Note({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
  });

  final int id;
  final Member author;
  final String text;
  final DateTime createdAt;

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'] as int,
      author: Member.fromJson(json['author'] as Map<String, dynamic>),
      text: json['text'] as String,
      // "2026-12-15T10:00:00Z" -> DateTime
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

enum BoardRole { owner, member }

/// The shortest form of a board: which boards hold a program
/// (GET /programs/{id}/boards).
class BoardRef {
  const BoardRef({
    required this.id,
    required this.name,
    required this.isSystem,
  });

  final int id;
  final String name;

  /// true only for "Saved": it cannot be renamed or deleted.
  final bool isSystem;

  factory BoardRef.fromJson(Map<String, dynamic> json) {
    return BoardRef(
      id: json['id'] as int,
      name: json['name'] as String,
      isSystem: json['is_system'] as bool,
    );
  }
}

/// A board in "My boards": name, count and up to 4 cover photos.
class BoardSummary extends BoardRef {
  const BoardSummary({
    required super.id,
    required super.name,
    required super.isSystem,
    required this.itemCount,
    required this.covers,
    required this.role,
  });

  final int itemCount;

  /// Up to 4 photo URLs for the collage. Empty for an empty board.
  final List<String> covers;

  /// owner = my board; member = someone invited me.
  final BoardRole role;

  bool get isOwner => role == BoardRole.owner;

  factory BoardSummary.fromJson(Map<String, dynamic> json) {
    final ref = BoardRef.fromJson(json);
    return BoardSummary(
      id: ref.id,
      name: ref.name,
      isSystem: ref.isSystem,
      itemCount: json['item_count'] as int,
      covers: List<String>.from(json['covers'] as List),
      role: BoardRole.values.byName(json['role'] as String),
    );
  }
}

/// GET /boards: the system "Saved" board apart from the user's own boards.
class Boards {
  const Boards({required this.saved, required this.boards});

  final BoardSummary saved;
  final List<BoardSummary> boards;

  factory Boards.fromJson(Map<String, dynamic> json) {
    return Boards(
      saved: BoardSummary.fromJson(json['saved'] as Map<String, dynamic>),
      boards: [
        for (final b in json['boards'] as List)
          BoardSummary.fromJson(b as Map<String, dynamic>),
      ],
    );
  }
}

/// One program on a board, with the members' notes about it.
class BoardItem {
  const BoardItem({
    required this.program,
    required this.addedAt,
    required this.notes,
  });

  /// The same short card as in the catalog.
  final Program program;
  final DateTime addedAt;
  final List<Note> notes;

  factory BoardItem.fromJson(Map<String, dynamic> json) {
    return BoardItem(
      program: Program.fromJson(json['program'] as Map<String, dynamic>),
      addedAt: DateTime.parse(json['added_at'] as String),
      notes: [
        for (final n in json['notes'] as List)
          Note.fromJson(n as Map<String, dynamic>),
      ],
    );
  }
}

/// An opened board (GET /boards/{id}): who is on it and what it holds.
class BoardDetail extends BoardSummary {
  const BoardDetail({
    required super.id,
    required super.name,
    required super.isSystem,
    required super.itemCount,
    required super.covers,
    required super.role,
    required this.owner,
    required this.members,
    required this.items,
  });

  final Member owner;

  /// Invited users (not the owner).
  final List<Member> members;
  final List<BoardItem> items;

  /// Compare needs at least two programs (TZ).
  bool get canCompare => items.length >= 2;

  /// A copy with some parts replaced. Screens change a board through these,
  /// so they can update at once from the server's short answers.
  BoardDetail copyWith({
    String? name,
    List<Member>? members,
    List<BoardItem>? items,
  }) {
    final newItems = items ?? this.items;
    return BoardDetail(
      id: id,
      name: name ?? this.name,
      isSystem: isSystem,
      itemCount: newItems.length,
      covers: covers,
      role: role,
      owner: owner,
      members: members ?? this.members,
      items: newItems,
    );
  }

  BoardDetail copyWithName(String name) => copyWith(name: name);

  BoardDetail withoutProgram(int programId) => copyWith(
    items: [
      for (final item in items)
        if (item.program.id != programId) item,
    ],
  );

  BoardDetail withNote(int programId, Note note) => copyWith(
    items: [
      for (final item in items)
        item.program.id == programId
            ? BoardItem(
                program: item.program,
                addedAt: item.addedAt,
                notes: [...item.notes, note],
              )
            : item,
    ],
  );

  BoardDetail withoutNote(int programId, int noteId) => copyWith(
    items: [
      for (final item in items)
        item.program.id == programId
            ? BoardItem(
                program: item.program,
                addedAt: item.addedAt,
                notes: [
                  for (final n in item.notes)
                    if (n.id != noteId) n,
                ],
              )
            : item,
    ],
  );

  factory BoardDetail.fromJson(Map<String, dynamic> json) {
    final summary = BoardSummary.fromJson(json);
    return BoardDetail(
      id: summary.id,
      name: summary.name,
      isSystem: summary.isSystem,
      itemCount: summary.itemCount,
      covers: summary.covers,
      role: summary.role,
      owner: Member.fromJson(json['owner'] as Map<String, dynamic>),
      members: [
        for (final m in json['members'] as List)
          Member.fromJson(m as Map<String, dynamic>),
      ],
      items: [
        for (final i in json['items'] as List)
          BoardItem.fromJson(i as Map<String, dynamic>),
      ],
    );
  }
}

/// "0 items", "1 item", "5 items".
String itemsLabel(int count) => count == 1 ? '1 item' : '$count items';
