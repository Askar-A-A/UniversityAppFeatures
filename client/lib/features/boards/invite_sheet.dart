import 'dart:async';

import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// Invite: find people by username and add them to the board; the owner
/// also sees the members and can remove them. Every change is reported
/// through [onChanged] at once, so the board behind updates too.
class InviteSheet extends StatefulWidget {
  const InviteSheet({super.key, required this.board, required this.onChanged});

  final BoardDetail board;
  final ValueChanged<BoardDetail> onChanged;

  @override
  State<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<InviteSheet> {
  late BoardDetail _board;
  List<Member> _found = const [];
  String _query = '';
  bool _searching = false;
  bool _busy = false;
  String? _error;

  /// Waits a moment after the last key press before searching,
  /// so typing "alice" sends one request, not five.
  Timer? _debounce;

  BoardsApi get _api => BoardsScope.read(context).api;

  @override
  void initState() {
    super.initState();
    _board = widget.board;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onTyped(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(text));
  }

  Future<void> _search(String text) async {
    final q = text.trim();
    setState(() {
      _query = q;
      _error = null;
    });
    // The server searches from 2 letters (a hint is shown instead).
    if (q.length < 2) {
      setState(() => _found = const []);
      return;
    }
    setState(() => _searching = true);
    try {
      final found = await _api.searchUsers(q);
      // An older answer must not replace a newer search.
      if (!mounted || q != _query) return;
      setState(() => _found = found);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _run(Future<BoardDetail> Function() request) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final board = await request();
      if (!mounted) return;
      setState(() => _board = board);
      widget.onChanged(board);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _invite(Member member) =>
      _run(() => _api.inviteMember(_board.id, member.username));

  void _remove(Member member) => _run(() async {
    await _api.removeMember(_board.id, member.id);
    return _board.copyWith(
      members: [
        for (final m in _board.members)
          if (m.id != member.id) m,
      ],
    );
  });

  String _message(Object e) => e is http.ClientException
      ? 'No connection to the server. Try again.'
      : '$e';

  @override
  Widget build(BuildContext context) {
    final memberIds = {_board.owner.id, for (final m in _board.members) m.id};
    return SafeArea(
      child: Padding(
        // Keeps the field above the keyboard.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Invite to "${_board.name}"',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text('Invited people see the board and can add notes.'),
              const SizedBox(height: 12),
              TextField(
                autofocus: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.alternate_email),
                  hintText: 'Username',
                  border: const OutlineInputBorder(),
                  suffix: _searching
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                ),
                onChanged: _onTyped,
                onSubmitted: _search,
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_query.length == 1)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Type at least 2 letters.'),
                )
              else if (_query.isNotEmpty && !_searching && _found.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Nobody found.'),
                ),
              for (final user in _found)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text('@${user.username}'),
                  trailing: memberIds.contains(user.id)
                      ? const Text('On the board')
                      : FilledButton(
                          onPressed: _busy ? null : () => _invite(user),
                          child: const Text('Invite'),
                        ),
                ),
              const SizedBox(height: 16),
              const Text(
                'Members',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(child: Icon(Icons.star)),
                title: Text('@${_board.owner.username}'),
                subtitle: const Text('Owner'),
              ),
              for (final member in _board.members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text('@${member.username}'),
                  trailing: IconButton(
                    tooltip: 'Remove from board',
                    onPressed: _busy ? null : () => _remove(member),
                    icon: const Icon(Icons.person_remove_outlined),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
