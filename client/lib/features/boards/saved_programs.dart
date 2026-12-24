import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:material_ui/material_ui.dart';

/// Which programs are bookmarked, shared by every screen, so the catalog
/// card and the full card always show the same bookmark (TZ).
///
/// All saved ids come with one request ([loadAll], GET /saved/ids);
/// saving and unsaving then update them here without asking again.
class SavedPrograms extends ChangeNotifier {
  SavedPrograms(this.api, this._auth) {
    _auth.addListener(_onAuthChanged);
  }

  final BoardsApi api;
  final AuthController _auth;

  /// Saved ids from the server; null until [loadAll] finished.
  Set<int>? _ids;
  bool _loading = false;

  /// Changes made on this phone after (or while) loading: they win.
  final Map<int, bool> _status = {};

  /// Programs with a request in flight: a second tap must do nothing.
  final Set<int> _busy = {};

  /// true / false, or null when unknown.
  bool? isSaved(int programId) =>
      _status[programId] ?? _ids?.contains(programId);

  bool isBusy(int programId) => _busy.contains(programId);

  /// Loads every saved id once per sign-in. Every bookmark calls it, but
  /// only the first call sends the request. Errors are ignored: the
  /// bookmarks stay empty and the next screen tries again.
  Future<void> loadAll() async {
    if (!_auth.isSignedIn || _ids != null || _loading) return;
    _loading = true;
    try {
      final ids = await api.savedIds();
      // Signed out while waiting: these ids belong to nobody now.
      if (!_auth.isSignedIn) return;
      _ids = ids;
      notifyListeners();
    } catch (_) {
    } finally {
      _loading = false;
    }
  }

  Future<void> save(int programId) async {
    await _run(programId, () => api.save(programId));
    _status[programId] = true;
    notifyListeners();
  }

  /// Removes the bookmark and, on the server, every board link of it.
  Future<void> unsave(int programId) async {
    await _run(programId, () => api.unsave(programId));
    _status[programId] = false;
    notifyListeners();
  }

  /// Adds the program to a board. TZ: that also puts it into Saved,
  /// so the bookmark becomes filled.
  Future<BoardDetail> addToBoard(int boardId, int programId) async {
    final board = await _run(programId, () => api.addItem(boardId, programId));
    _status[programId] = true;
    notifyListeners();
    return board;
  }

  /// The user's own boards that hold the program (not Saved): to warn
  /// before removing the bookmark.
  Future<List<BoardRef>> themedBoardsOf(int programId) async {
    final boards = await _run(
      programId,
      () => api.boardsWithProgram(programId),
    );
    return [
      for (final b in boards)
        if (!b.isSystem) b,
    ];
  }

  /// Marks the program busy while [request] runs.
  Future<T> _run<T>(int programId, Future<T> Function() request) async {
    _busy.add(programId);
    notifyListeners();
    try {
      return await request();
    } finally {
      _busy.remove(programId);
      notifyListeners();
    }
  }

  void _onAuthChanged() {
    // Another user (or a guest) must not see the previous user's bookmarks.
    if (!_auth.isSignedIn && (_status.isNotEmpty || _ids != null)) {
      _status.clear();
      _ids = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}

/// Gives screens the [SavedPrograms] (and through it the [BoardsApi]),
/// like [AuthScope] does for the sign-in state.
class BoardsScope extends InheritedNotifier<SavedPrograms> {
  const BoardsScope({
    super.key,
    required SavedPrograms saved,
    required super.child,
  }) : super(notifier: saved);

  /// Subscribes: the widget rebuilds when a bookmark changes.
  static SavedPrograms of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<BoardsScope>();
    assert(scope != null, 'No BoardsScope above this widget (see main.dart)');
    return scope!.notifier!;
  }

  /// For button handlers: no subscription.
  static SavedPrograms read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<BoardsScope>();
    assert(scope != null, 'No BoardsScope above this widget (see main.dart)');
    return scope!.notifier!;
  }
}
