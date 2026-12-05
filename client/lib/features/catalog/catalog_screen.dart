import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail_screen.dart';
import 'package:material_ui/material_ui.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    this.countryCodes = const [],
    this.fieldIds = const [],
  });

  /// Empty = all countries.
  final List<String> countryCodes;

  /// Empty = all fields.
  final List<String> fieldIds;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final Future<ProgramPage> _programsFuture;

  @override
  void initState() {
    super.initState();
    _programsFuture = fetchPrograms(
      countryCodes: widget.countryCodes,
      fieldIds: widget.fieldIds,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Programs')),
      body: FutureBuilder<ProgramPage>(
        future: _programsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load programs:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final page = snapshot.data!;
          final programs = page.items;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  resultCountLabel(page.totalPrograms, page.totalUniversities),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: programs.isEmpty
                    ? const _EmptyResult()
                    : ListView.builder(
                        itemCount: programs.length,
                        itemBuilder: (context, index) {
                          final program = programs[index];
                          return ListTile(
                            title: Text(program.programName),
                            subtitle: Text(program.university.name),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) => ProgramDetailScreen(
                                    // the whole list, so "Next university"
                                    // knows what comes after this card
                                    programIds: [
                                      for (final p in programs) p.id,
                                    ],
                                    index: index,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "3 options · 2 universities", "1 option · 1 university".
String resultCountLabel(int programs, int universities) {
  final options = programs == 1 ? 'option' : 'options';
  final unis = universities == 1 ? 'university' : 'universities';
  return '$programs $options · $universities $unis';
}

/// Shown when no program matches the chosen conditions.
class _EmptyResult extends StatelessWidget {
  const _EmptyResult();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'No programs match these conditions.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Change conditions'),
            ),
          ],
        ),
      ),
    );
  }
}
