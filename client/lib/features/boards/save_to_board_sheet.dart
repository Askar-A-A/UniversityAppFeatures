import 'package:client/features/auth/unlock_screen.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/new_board_dialog.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// "Save to board": a guest signs in first, then picks a board or
/// creates a new one. Shows "Saved to Budget picks" (the board) at the end.
Future<void> saveToBoard(BuildContext context, int programId) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await requireSignIn(context)) return;
  if (!context.mounted) return;
  final boardName = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SaveToBoardSheet(programId: programId),
  );
  if (boardName != null) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Saved to $boardName')));
  }
}

/// The user's boards; the ones that already hold the program are ticked.
/// Closes with the name of the board the program was added to.
class SaveToBoardSheet extends StatefulWidget {
  const SaveToBoardSheet({super.key, required this.programId});

  final int programId;

  @override
  State<SaveToBoardSheet> createState() => _SaveToBoardSheetState();
}

class _SaveToBoardSheetState extends State<SaveToBoardSheet> {
  late Future<_SheetData> _data;

  /// A request is running: taps do nothing (no duplicates, TZ).
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_SheetData> _load() async {
    final api = BoardsScope.read(context).api;
    // Both requests at the same time, not one after the other.
    final (boards, holding) = await (
      api.fetchBoards(),
      api.boardsWithProgram(widget.programId),
    ).wait;
    return _SheetData(
      // Only the owner may add programs: boards shared with me are left out.
      boards: [
        for (final b in boards.boards)
          if (b.isOwner) b,
      ],
      holdingIds: {for (final b in holding) b.id},
    );
  }

  Future<void> _addTo(BoardSummary board) async {
    await _guard(() async {
      await BoardsScope.read(context).addToBoard(board.id, widget.programId);
      if (mounted) Navigator.of(context).pop(board.name);
    });
  }

  Future<void> _createAndAdd() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const NewBoardDialog(),
    );
    if (name == null || !mounted) return;
    await _guard(() async {
      final saved = BoardsScope.read(context);
      final board = await saved.api.createBoard(name);
      // TZ: a board made from "Save to board" gets the program at once.
      await saved.addToBoard(board.id, widget.programId);
      if (mounted) Navigator.of(context).pop(board.name);
    });
  }

  /// Runs [action] once at a time and shows its error inside the sheet.
  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on http.ClientException {
      _fail('No connection to the server. Try again.');
    } on SignedOutException catch (e) {
      _fail('$e');
    } on BoardsException catch (e) {
      _fail('$e');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  void _retry() {
    setState(() {
      _data = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Save to board',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: FutureBuilder<_SheetData>(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Could not load boards:\n${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _retry,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    );
                  }
                  final data = snapshot.data!;
                  return ListView(
                    children: [
                      ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.add)),
                        title: const Text('New board'),
                        enabled: !_busy,
                        onTap: _createAndAdd,
                      ),
                      for (final board in data.boards)
                        _BoardTile(
                          board: board,
                          alreadyHere: data.holdingIds.contains(board.id),
                          enabled: !_busy,
                          onTap: () => _addTo(board),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetData {
  const _SheetData({required this.boards, required this.holdingIds});

  /// The user's boards without Saved (it is filled automatically).
  final List<BoardSummary> boards;

  /// Boards that already hold the program.
  final Set<int> holdingIds;
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.board,
    required this.alreadyHere,
    required this.enabled,
    required this.onTap,
  });

  final BoardSummary board;
  final bool alreadyHere;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = board.covers.isEmpty ? null : board.covers.first;
    final count = itemsLabel(board.itemCount);
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: 40,
          child: cover == null
              ? const ColoredBox(
                  color: Color(0xFFE0E0E0),
                  child: Icon(Icons.dashboard_outlined),
                )
              : Image.network(
                  cover,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const ColoredBox(color: Color(0xFFE0E0E0)),
                ),
        ),
      ),
      title: Text(board.name),
      subtitle: Text(alreadyHere ? '$count · already here' : count),
      trailing: alreadyHere ? const Icon(Icons.check) : null,
      // A program is counted once per board (TZ): no second add.
      enabled: enabled && !alreadyHere,
      onTap: onTap,
    );
  }
}
