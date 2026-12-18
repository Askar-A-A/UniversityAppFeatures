import 'package:client/features/auth/profile_button.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/board_screen.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/new_board_dialog.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:client/features/catalog/catalog_screen.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// "My boards": the Saved block with a collage on top, the user's boards
/// in a grid below. Each own board has a "…" menu: Rename, Clear, Delete.
class MyBoardsScreen extends StatefulWidget {
  const MyBoardsScreen({super.key});

  @override
  State<MyBoardsScreen> createState() => _MyBoardsScreenState();
}

class _MyBoardsScreenState extends State<MyBoardsScreen> {
  Boards? _boards;
  Object? _error;

  /// A change (create, rename...) is running: no second one meanwhile.
  bool _busy = false;

  BoardsApi get _api => BoardsScope.read(context).api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final boards = await _api.fetchBoards();
      if (!mounted) return;
      setState(() {
        _boards = boards;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _boards = null;
    });
    _load();
  }

  /// Runs a change once at a time; the screen is updated from the
  /// server's answer ([apply]), without loading everything again.
  Future<void> _change<T>(
    Future<T> Function() request,
    void Function(Boards boards, T result) apply, {
    String? done,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await request();
      if (!mounted) return;
      setState(() => apply(_boards!, result));
      if (done != null) _show(messenger, done);
    } on http.ClientException {
      _show(messenger, 'No connection to the server. Try again.');
    } on SignedOutException catch (e) {
      _show(messenger, '$e');
      if (mounted) Navigator.of(context).pop(); // nothing to show a guest
    } on BoardsException catch (e) {
      _show(messenger, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Replaces one board in the list with its new version.
  void _replace(Boards boards, BoardSummary updated) {
    final i = boards.boards.indexWhere((b) => b.id == updated.id);
    if (i >= 0) boards.boards[i] = updated;
  }

  /// Opens a board; reloads the list afterwards (counts may have changed).
  Future<void> _open(BoardSummary board) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => BoardScreen(boardId: board.id, title: board.name),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _create() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const NewBoardDialog(),
    );
    if (name == null) return;
    await _change(
      () => _api.createBoard(name),
      (boards, board) => boards.boards.insert(0, board),
      done: 'Board "$name" created',
    );
  }

  Future<void> _rename(BoardSummary board) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => NewBoardDialog(
        title: 'Rename board',
        initialName: board.name,
        actionLabel: 'Save',
      ),
    );
    if (name == null || name == board.name) return;
    await _change(() => _api.renameBoard(board.id, name), _replace);
  }

  Future<void> _clear(BoardSummary board) async {
    final ok = await _confirm(
      title: 'Clear "${board.name}"?',
      text:
          '${itemsLabel(board.itemCount)} will be removed from this board. '
          'They stay in Saved.',
      action: 'Clear',
    );
    if (!ok) return;
    await _change(
      () => _api.clearBoard(board.id),
      _replace, // the answer is the emptied board
      done: '"${board.name}" is empty now',
    );
  }

  Future<void> _delete(BoardSummary board) async {
    final ok = await _confirm(
      title: 'Delete "${board.name}"?',
      text: 'The board will be deleted. Its programs stay in Saved.',
      action: 'Delete',
    );
    if (!ok) return;
    await _change(
      () => _api.deleteBoard(board.id),
      (boards, _) => boards.boards.removeWhere((b) => b.id == board.id),
      done: '"${board.name}" deleted',
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PLGRM'),
        actions: [
          IconButton(
            tooltip: 'New board',
            onPressed: _boards == null || _busy ? null : _create,
            icon: const Icon(Icons.add),
          ),
          const ProfileButton(),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not load boards:\n$error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _retry, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    final boards = _boards;
    if (boards == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load, // pull down to load again
      child: CustomScrollView(
        slivers: [
          if (_busy) const SliverToBoxAdapter(child: LinearProgressIndicator()),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: _SavedBlock(
                saved: boards.saved,
                onOpen: () => _open(boards.saved),
              ),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: Text(
                'My boards',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          if (boards.boards.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.all(16),
              sliver: SliverToBoxAdapter(
                child: Text('No boards yet. Tap + to create one.'),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.8,
              children: [
                for (final board in boards.boards)
                  _BoardTile(
                    board: board,
                    onOpen: () => _open(board),
                    onRename: () => _rename(board),
                    onClear: () => _clear(board),
                    onDelete: () => _delete(board),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Saved: count + collage, or the empty state with "Explore universities".
class _SavedBlock extends StatelessWidget {
  const _SavedBlock({required this.saved, required this.onOpen});

  final BoardSummary saved;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final empty = saved.itemCount == 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: empty ? null : onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!empty)
              AspectRatio(aspectRatio: 2, child: Collage(urls: saved.covers)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.bookmark),
                      const SizedBox(width: 8),
                      Text(saved.name, style: text.titleLarge),
                      const Spacer(),
                      Text(itemsLabel(saved.itemCount)),
                    ],
                  ),
                  if (empty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Tap the bookmark on any program to keep it here.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => exploreUniversities(context),
                      child: const Text('Explore universities'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One board in the grid: cover, name, count and the "…" menu.
class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.board,
    required this.onOpen,
    required this.onRename,
    required this.onClear,
    required this.onDelete,
  });

  final BoardSummary board;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onClear;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: SizedBox.expand(child: Collage(urls: board.covers)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        board.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        board.isOwner
                            ? itemsLabel(board.itemCount)
                            : '${itemsLabel(board.itemCount)} · shared',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                // Only the owner changes a board; Saved has no menu at all.
                if (board.isOwner && !board.isSystem)
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Board menu',
                    icon: const Icon(Icons.more_horiz),
                    onSelected: (action) => action(),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: onRename,
                        child: const Text('Rename'),
                      ),
                      PopupMenuItem(
                        value: onClear,
                        enabled: board.itemCount > 0,
                        child: const Text('Clear board'),
                      ),
                      PopupMenuItem(
                        value: onDelete,
                        child: const Text('Delete board'),
                      ),
                    ],
                  )
                else
                  const SizedBox(height: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Up to 4 photos: 1 fills the box, 2–4 make a 2×2 grid.
/// No photos: a grey placeholder.
class Collage extends StatelessWidget {
  const Collage({super.key, required this.urls});

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    const grey = ColoredBox(
      color: Color(0xFFE0E0E0),
      child: Center(child: Icon(Icons.dashboard_outlined)),
    );
    Widget photo(String url) => Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => grey,
    );
    if (urls.isEmpty) return grey;
    if (urls.length == 1) return photo(urls.first);
    final four = urls.take(4).toList();
    Widget cell(int i) => Expanded(
      child: i < four.length
          ? SizedBox.expand(child: photo(four[i]))
          : const ColoredBox(color: Color(0xFFEEEEEE)),
    );
    return Column(
      children: [
        Expanded(child: Row(children: [cell(0), cell(1)])),
        Expanded(child: Row(children: [cell(2), cell(3)])),
      ],
    );
  }
}
