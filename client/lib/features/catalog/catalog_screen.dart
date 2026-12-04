import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/program.dart';
import 'package:material_ui/material_ui.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.countryCodes = const []});

  /// Empty = all countries.
  final List<String> countryCodes;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final Future<List<Program>> _programsFuture;

  @override
  void initState() {
    super.initState();
    _programsFuture = fetchPrograms(countryCodes: widget.countryCodes);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Programs')),
      body: FutureBuilder<List<Program>>(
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
          final programs = snapshot.data!;
          return ListView.builder(
            itemCount: programs.length,
            itemBuilder: (context, index) {
              final program = programs[index];
              return ListTile(
                title: Text(program.programName),
                subtitle: Text(program.university.name),
              );
            },
          );
        },
      ),
    );
  }
}
