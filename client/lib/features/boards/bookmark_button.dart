import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/auth/unlock_screen.dart';
import 'package:client/features/boards/board_models.dart';
import 'package:client/features/boards/boards_api.dart';
import 'package:client/features/boards/saved_programs.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// The bookmark of one program: one tap saves it to Saved, a tap on a
/// filled bookmark offers to remove it. A guest is asked to sign in first,
/// and the save then finishes by itself (TZ).
class BookmarkButton extends StatefulWidget {
  const BookmarkButton({
    super.key,
    required this.programId,
    this.color,
    this.loadStatus = false,
  });

  final int programId;
  final Color? color;

  /// Ask the server whether the program is saved (the full card does;
  /// the catalog would need one request per card, so it does not).
  final bool loadStatus;

  @override
  State<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends State<BookmarkButton> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs at start and again after sign-in (AuthScope changes).
    if (widget.loadStatus && AuthScope.of(context).isSignedIn) {
      final saved = BoardsScope.read(context);
      // After this frame: changing state in the middle of a build is an error.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => saved.load(widget.programId),
      );
    }
  }

  Future<void> _onPressed() async {
    final saved = BoardsScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final id = widget.programId;

    if (!await requireSignIn(context)) return; // cancelled: nothing changes
    if (!mounted) return;

    try {
      if (saved.isSaved(id) == true) {
        final themed = await saved.themedBoardsOf(id);
        if (!mounted) return;
        final remove = await showDialog<bool>(
          context: context,
          builder: (context) => RemoveBookmarkDialog(boards: themed),
        );
        if (remove != true) return;
        await saved.unsave(id);
        _show(messenger, 'Removed from Saved');
      } else {
        await saved.save(id);
        _show(messenger, 'Saved');
      }
    } on http.ClientException {
      _show(messenger, 'No connection to the server. Try again.');
    } on SignedOutException catch (e) {
      _show(messenger, '$e');
    } on BoardsException catch (e) {
      _show(messenger, '$e');
    }
  }

  void _show(ScaffoldMessengerState messenger, String text) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = AuthScope.of(context).isSignedIn;
    final saved = BoardsScope.of(context);
    final isSaved = signedIn && saved.isSaved(widget.programId) == true;
    final busy = saved.isBusy(widget.programId);
    return IconButton(
      tooltip: isSaved ? 'Remove from Saved' : 'Save',
      color: widget.color,
      // null while a request runs: a second tap must not send another one
      onPressed: busy ? null : _onPressed,
      icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
    );
  }
}

/// TZ: if the program is also on the user's own boards, list them and ask.
class RemoveBookmarkDialog extends StatelessWidget {
  const RemoveBookmarkDialog({super.key, required this.boards});

  final List<BoardRef> boards;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Remove from Saved?'),
      content: Text(
        boards.isEmpty
            ? 'The program will disappear from Saved.'
            : 'It will also be removed from: '
                  '${boards.map((b) => b.name).join(', ')}.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Remove'),
        ),
      ],
    );
  }
}
