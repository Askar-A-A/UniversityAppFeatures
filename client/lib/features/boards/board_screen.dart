import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/compare_screen.dart';
import 'package:client/features/boards/compare_sheet.dart';
import 'package:client/features/boards/invite_sheet.dart';
import 'package:client/features/boards/new_board_dialog.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:client/features/catalog/catalog_screen.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail_screen.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// One opened board: its programs with notes, and the board actions.
/// Closes with true if the board was deleted or left, so My boards reloads.
class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key, required this.boardId, required this.title});

  final int boardId;

  /// Shown in the app bar while the board loads.
  final String title;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  BoardDetail? _board;
  Object? _error;
  bool _busy = false;

  /// Search inside the board: null = the search field is hidden.
  String? _query;

  SavedPrograms get _saved => BoardsScope.read(context);
  BoardsApi get _api => _saved.api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final board = await _api.fetchBoard(widget.boardId);
      if (!mounted) return;
      setState(() {
        _board = board;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  /// Runs one change at a time and shows errors at the bottom.
  /// Returns false if it failed.
  Future<bool> _change(Future<void> Function() action, {String? done}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (done != null) _show(messenger, done);
      return true;
    } on http.ClientException {
      _show(messenger, 'No connection to the server. Try again.');
    } on SignedOutException catch (e) {
      _show(messenger, '$e');
      if (mounted) Navigator.of(context).pop();
    } on BoardsException catch (e) {
      _show(messenger, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return false;
  }

  void _show(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _set(BoardDetail board) {
    if (mounted) setState(() => _board = board);
  }

  // ---------- board menu ----------

  Future<void> _rename() async {
    final board = _board!;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => NewBoardDialog(
        title: 'Rename board',
        initialName: board.name,
        actionLabel: 'Save',
      ),
    );
    if (name == null || name == board.name) return;
    await _change(() async {
      final renamed = await _api.renameBoard(board.id, name);
      _set(board.copyWithName(renamed.name));
    });
  }

  Future<void> _clear() async {
    final board = _board!;
    final ok = await _confirm(
      title: 'Clear "${board.name}"?',
      text:
          '${itemsLabel(board.itemCount)} will be removed from this board. '
          'They stay in Saved.',
      action: 'Clear',
    );
    if (!ok) return;
    await _change(() async => _set(await _api.clearBoard(board.id)));
  }

  Future<void> _delete() async {
    final board = _board!;
    final ok = await _confirm(
      title: 'Delete "${board.name}"?',
      text: 'The board will be deleted. Its programs stay in Saved.',
      action: 'Delete',
    );
    if (!ok) return;
    final deleted = await _change(() => _api.deleteBoard(board.id));
    if (deleted && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _leave() async {
    final board = _board!;
    final me = AuthScope.read(context).user;
    if (me == null) return;
    final ok = await _confirm(
      title: 'Leave "${board.name}"?',
      text: 'You will no longer see this board.',
      action: 'Leave',
    );
    if (!ok) return;
    final left = await _change(() => _api.removeMember(board.id, me.id));
    if (left && mounted) Navigator.of(context).pop(true);
  }

  Future<bool> _confirm({
    required String title,
    required String text,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  // ---------- actions row ----------

  Future<void> _invite() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => InviteSheet(board: _board!, onChanged: _set),
    );
  }

  void _share() {
    final board = _board!;
    SharePlus.instance.share(ShareParams(text: boardShareText(board)));
  }

  /// Pick 2–3 programs in the sheet, then open them in columns.
  /// Back on the compare screen returns here, to the same board.
  Future<void> _compare() async {
    final board = _board!;
    final ids = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => CompareSheet(board: board),
    );
    if (ids == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CompareScreen(
          boardId: board.id,
          boardName: board.name,
          programIds: ids,
        ),
      ),
    );
  }

  void _pdf() {
    // The server answers 501 for now (GET /boards/{id}/pdf).
    _show(ScaffoldMessenger.of(context), 'PDF export is coming soon');
  }

  // ---------- programs and notes ----------

  Future<void> _remove(Program program) async {
    final board = _board!;
    await _change(() async {
      if (board.isSystem) {
        // Out of Saved = the bookmark is removed everywhere (TZ).
        await _saved.unsave(program.id);
        _set(board.withoutProgram(program.id));
      } else {
        _set(await _api.removeItem(board.id, program.id));
      }
    }, done: 'Removed from ${board.name}');
  }

  void _open(Program program) {
    final ids = [for (final item in _board!.items) item.program.id];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProgramDetailScreen(
          programIds: ids,
          index: ids.indexOf(program.id),
        ),
      ),
    );
  }

  Future<void> _addNote(Program program) async {
    final text = await showDialog<String>(
      context: context,
      builder: (context) => const _NoteDialog(),
    );
    if (text == null) return;
    final board = _board!;
    await _change(() async {
      final note = await _api.addNote(board.id, program.id, text);
      _set(board.withNote(program.id, note));
    });
  }

  Future<void> _deleteNote(Program program, Note note) async {
    final board = _board!;
    await _change(() async {
      await _api.deleteNote(board.id, program.id, note.id);
      _set(board.withoutNote(program.id, note.id));
    });
  }

  // ---------- layout ----------

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final me = AuthScope.of(context).user;
    final canManage = board != null && board.isOwner && !board.isSystem;
    return Scaffold(
      appBar: AppBar(
        title: Text(board?.name ?? widget.title),
        actions: [
          if (board != null && board.items.isNotEmpty)
            IconButton(
              tooltip: 'Search',
              onPressed: () =>
                  setState(() => _query = _query == null ? '' : null),
              icon: Icon(_query == null ? Icons.search : Icons.search_off),
            ),
          if (canManage)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Board menu',
              icon: const Icon(Icons.more_horiz),
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                PopupMenuItem(value: _rename, child: const Text('Rename')),
                PopupMenuItem(
                  value: _clear,
                  enabled: board.items.isNotEmpty,
                  child: const Text('Clear board'),
                ),
                PopupMenuItem(
                  value: _delete,
                  child: const Text('Delete board'),
                ),
              ],
            )
          else if (board != null && !board.isOwner)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Board menu',
              icon: const Icon(Icons.more_horiz),
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                PopupMenuItem(value: _leave, child: const Text('Leave board')),
              ],
            ),
        ],
      ),
      body: _body(board, me?.id),
    );
  }

  Widget _body(BoardDetail? board, int? myId) {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not load the board:\n$error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _retry, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    if (board == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final items = filterItems(board.items, _query ?? '');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (_busy) const LinearProgressIndicator(),
          _Header(board: board),
          _ActionsRow(
            board: board,
            onInvite: _invite,
            onShare: _share,
            onCompare: _compare,
            onPdf: _pdf,
          ),
          if (_query != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'University, program or city',
                  border: OutlineInputBorder(),
                ),
                onChanged: (text) => setState(() => _query = text),
              ),
            ),
          if (board.items.isEmpty)
            const _EmptyBoard()
          else if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nothing found on this board.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final item in items)
            _ItemCard(
              item: item,
              canDeleteNote: (note) => note.author.id == myId || board.isOwner,
              onOpen: () => _open(item.program),
              // the server lets only the owner add or remove programs
              onRemove: board.isOwner ? () => _remove(item.program) : null,
              onAddNote: () => _addNote(item.program),
              onDeleteNote: (note) => _deleteNote(item.program, note),
            ),
        ],
      ),
    );
  }
}

/// Programs whose university, program name or city contain [query].
List<BoardItem> filterItems(List<BoardItem> items, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return items;
  return [
    for (final item in items)
      if ([
        item.program.university.name,
        item.program.programName,
        item.program.city,
      ].any((text) => text.toLowerCase().contains(q)))
        item,
  ];
}

/// Text for Share: the board name and one line per program.
String boardShareText(BoardDetail board) {
  final lines = [
    for (final item in board.items)
      '• ${item.program.university.name} — ${item.program.programName}, '
          '${item.program.city}',
  ];
  return 'My PLGRM board "${board.name}":\n${lines.join('\n')}';
}

class _Header extends StatelessWidget {
  const _Header({required this.board});

  final BoardDetail board;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final people = [board.owner, ...board.members];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(itemsLabel(board.itemCount), style: text.titleMedium),
          if (board.members.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'With ${people.map((m) => '@${m.username}').join(', ')}',
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Invite, Share, Compare, Create PDF. TZ: with 0 programs all are off
/// (except Invite); Share and PDF need 1; Compare needs 2.
class _ActionsRow extends StatelessWidget {
  const _ActionsRow({
    required this.board,
    required this.onInvite,
    required this.onShare,
    required this.onCompare,
    required this.onPdf,
  });

  final BoardDetail board;
  final VoidCallback onInvite;
  final VoidCallback onShare;
  final VoidCallback onCompare;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    final hasItems = board.items.isNotEmpty;
    // Saved is personal; only the owner invites.
    final canInvite = board.isOwner && !board.isSystem;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          if (canInvite) _action(Icons.person_add_alt, 'Invite', onInvite),
          _action(Icons.ios_share, 'Share', hasItems ? onShare : null),
          _action(
            Icons.compare_arrows,
            'Compare',
            board.canCompare ? onCompare : null,
          ),
          _action(
            Icons.picture_as_pdf_outlined,
            'Create PDF',
            hasItems ? onPdf : null,
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback? onTap) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    ),
  );
}

class _EmptyBoard extends StatelessWidget {
  const _EmptyBoard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.bookmark_border, size: 48),
          const SizedBox(height: 12),
          Text(
            'Save your first choice',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Open a program and tap "Save to board" to add it here.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => exploreUniversities(context),
            child: const Text('Explore universities'),
          ),
        ],
      ),
    );
  }
}

/// One program on the board with its notes.
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.canDeleteNote,
    required this.onOpen,
    required this.onRemove,
    required this.onAddNote,
    required this.onDeleteNote,
  });

  final BoardItem item;
  final bool Function(Note note) canDeleteNote;
  final VoidCallback onOpen;

  /// null for a member: no remove button.
  final VoidCallback? onRemove;
  final VoidCallback onAddNote;
  final void Function(Note note) onDeleteNote;

  @override
  Widget build(BuildContext context) {
    final program = item.program;
    final text = Theme.of(context).textTheme;
    final photo = program.photos.isEmpty ? null : program.photos.first;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpen,
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 88,
                  child: photo == null
                      ? const ColoredBox(
                          color: Color(0xFFE0E0E0),
                          child: Icon(Icons.school_outlined),
                        )
                      : Image.network(
                          photo,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const ColoredBox(color: Color(0xFFE0E0E0)),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(program.university.name, style: text.titleSmall),
                      Text(program.programName),
                      Text(
                        '${program.city}, ${program.countryName} · '
                        '${moneyLabel(program.costPerYear)}',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: 'Remove from board',
                    onPressed: onRemove,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          for (final note in item.notes)
            ListTile(
              dense: true,
              leading: const Icon(Icons.sticky_note_2_outlined, size: 20),
              title: Text(note.text),
              subtitle: Text('@${note.author.username}'),
              trailing: canDeleteNote(note)
                  ? IconButton(
                      tooltip: 'Delete note',
                      onPressed: () => onDeleteNote(note),
                      icon: const Icon(Icons.delete_outline, size: 20),
                    )
                  : null,
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onAddNote,
              icon: const Icon(Icons.add_comment_outlined, size: 18),
              label: const Text('Add note'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A text field for a note. Add is off while it is empty.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _text.text.trim();
    return AlertDialog(
      title: const Text('Add note'),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: 1000, // the server's limit
        maxLines: 4,
        minLines: 1,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Everyone on the board will see it',
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: text.isEmpty
              ? null
              : () => Navigator.of(context).pop(text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
