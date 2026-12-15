import 'package:material_ui/material_ui.dart';

/// "+ New board": a name field with Cancel and Create board.
/// Create is off while the name is empty or only spaces (TZ).
/// Closes with the trimmed name, or null on Cancel.
/// [initialName] + [actionLabel] let the same dialog rename a board.
class NewBoardDialog extends StatefulWidget {
  const NewBoardDialog({
    super.key,
    this.title = 'New board',
    this.initialName = '',
    this.actionLabel = 'Create board',
  });

  final String title;
  final String initialName;
  final String actionLabel;

  @override
  State<NewBoardDialog> createState() => _NewBoardDialogState();
}

class _NewBoardDialogState extends State<NewBoardDialog> {
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _trimmed => _name.text.trim();

  void _submit() {
    if (_trimmed.isEmpty) return;
    Navigator.of(context).pop(_trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _name,
        autofocus: true, // the keyboard opens at once (TZ)
        maxLength: 100, // the server's limit
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Board name'),
        onChanged: (_) => setState(() {}), // re-check the Create button
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _trimmed.isEmpty ? null : _submit,
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
