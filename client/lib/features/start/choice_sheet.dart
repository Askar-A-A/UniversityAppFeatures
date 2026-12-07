import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/catalog_options.dart';
import 'package:material_ui/material_ui.dart';

/// One option in a picker: [id] goes to the server, [name] is shown.
class Choice {
  const Choice({required this.id, required this.name});

  final String id;
  final String name;
}

/// Which list from /catalog/options a picker shows.
typedef ChoicesOf = List<Choice> Function(CatalogOptions options);

List<Choice> countryChoices(CatalogOptions options) => [
  for (final c in options.countries) Choice(id: c.code, name: c.name),
];

List<Choice> fieldChoices(CatalogOptions options) => [
  for (final f in options.fields) Choice(id: f.id, name: f.name),
];

/// Bottom sheet with checkboxes, used for both Country and Field.
/// Closes with the chosen items (empty list = all),
/// or with null when dismissed without pressing Done.
class ChoiceSheet extends StatefulWidget {
  const ChoiceSheet({
    super.key,
    required this.title,
    required this.allLabel,
    required this.choicesOf,
    this.initialIds = const {},
  });

  final String title;

  /// Text of the reset button, e.g. "All countries".
  final String allLabel;

  final ChoicesOf choicesOf;

  /// Ids that are already ticked when the sheet opens.
  final Set<String> initialIds;

  @override
  State<ChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<ChoiceSheet> {
  late final Future<CatalogOptions> _optionsFuture;
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _optionsFuture = fetchCatalogOptions();
    _selected = {...widget.initialIds}; // a copy, so closing changes nothing
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 420,
        child: FutureBuilder<CatalogOptions>(
          future: _optionsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load options:\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final choices = widget.choicesOf(snapshot.data!);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_selected.clear),
                        child: Text(widget.allLabel),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: choices.length,
                    itemBuilder: (context, index) {
                      final choice = choices[index];
                      return CheckboxListTile(
                        title: Text(choice.name),
                        value: _selected.contains(choice.id),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selected.add(choice.id);
                            } else {
                              _selected.remove(choice.id);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: () {
                      final chosen = choices
                          .where((c) => _selected.contains(c.id))
                          .toList();
                      Navigator.of(context).pop(chosen);
                    },
                    child: const Text('Done'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Opens a [ChoiceSheet]; returns null if it was closed without Done.
Future<List<Choice>?> pickChoices(
  BuildContext context, {
  required String title,
  required String allLabel,
  required ChoicesOf choicesOf,
  required List<Choice> current,
}) {
  return showModalBottomSheet<List<Choice>>(
    context: context,
    isScrollControlled: true,
    builder: (context) => ChoiceSheet(
      title: title,
      allLabel: allLabel,
      choicesOf: choicesOf,
      initialIds: current.map((c) => c.id).toSet(),
    ),
  );
}
