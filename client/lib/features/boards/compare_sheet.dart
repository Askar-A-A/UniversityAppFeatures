import 'package:client/features/boards/board_models.dart';
import 'package:material_ui/material_ui.dart';

/// The most programs compared at once (TZ: two or three).
const maxCompared = 3;

/// "Compare universities": pick 2–3 programs of this board.
/// Closes with the chosen ids in board order, or null (the cross).
class CompareSheet extends StatefulWidget {
  const CompareSheet({super.key, required this.board});

  final BoardDetail board;

  @override
  State<CompareSheet> createState() => _CompareSheetState();
}

class _CompareSheetState extends State<CompareSheet> {
  final Set<int> _chosen = {};

  void _toggle(int programId) {
    setState(() {
      if (!_chosen.remove(programId)) _chosen.add(programId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.board.items;
    final full = _chosen.length >= maxCompared;
    final ready = _chosen.length >= 2;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Compare universities',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final item in items)
                    _Row(
                      item: item,
                      checked: _chosen.contains(item.program.id),
                      // With three chosen the rest are dimmed: untick one
                      // first to pick another (TZ).
                      enabled: full ? _chosen.contains(item.program.id) : true,
                      onChanged: () => _toggle(item.program.id),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!ready)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Choose two or three options.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  FilledButton(
                    onPressed: ready
                        ? () => Navigator.of(context).pop([
                            // board order, so the columns are predictable
                            for (final item in items)
                              if (_chosen.contains(item.program.id))
                                item.program.id,
                          ])
                        : null,
                    child: Text(
                      ready ? 'Compare (${_chosen.length})' : 'Compare',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.item,
    required this.checked,
    required this.enabled,
    required this.onChanged,
  });

  final BoardItem item;
  final bool checked;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final program = item.program;
    final photo = program.photos.isEmpty ? null : program.photos.first;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: CheckboxListTile(
        value: checked,
        enabled: enabled,
        onChanged: (_) => onChanged(),
        secondary: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox.square(
            dimension: 44,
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
        ),
        title: Text(program.university.name),
        subtitle: Text(program.programName),
      ),
    );
  }
}
