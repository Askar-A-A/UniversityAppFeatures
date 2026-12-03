import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/catalog_options.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom sheet for choosing countries.
/// Closes with the chosen countries (empty list = all countries),
/// or with null when dismissed without pressing Done.
class CountrySheet extends StatefulWidget {
  const CountrySheet({super.key, this.initialCodes = const {}});

  /// Codes that are already ticked when the sheet opens.
  final Set<String> initialCodes;

  @override
  State<CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<CountrySheet> {
  late final Future<CatalogOptions> _optionsFuture;
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _optionsFuture = fetchCatalogOptions();
    _selected = {...widget.initialCodes}; // a copy, so Cancel changes nothing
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
                    'Could not load countries:\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final countries = snapshot.data!.countries;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Country',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_selected.clear),
                        child: const Text('All countries'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: countries.length,
                    itemBuilder: (context, index) {
                      final country = countries[index];
                      return CheckboxListTile(
                        title: Text(country.name),
                        value: _selected.contains(country.code),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selected.add(country.code);
                            } else {
                              _selected.remove(country.code);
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
                      final chosen = countries
                          .where((c) => _selected.contains(c.code))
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
