import 'package:client/features/catalog/catalog_screen.dart';
import 'package:client/features/start/choice_sheet.dart';
import 'package:client/features/start/selector_button.dart';
import 'package:material_ui/material_ui.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  /// Chosen countries and fields. Empty = all.
  List<Choice> _countries = [];
  List<Choice> _fields = [];

  /// Opens a picker; returns null if it was closed without Done.
  Future<List<Choice>?> _pick({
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

  Future<void> _chooseCountries() async {
    final chosen = await _pick(
      title: 'Country',
      allLabel: 'All countries',
      choicesOf: countryChoices,
      current: _countries,
    );
    if (chosen == null) return; // closed without Done: keep the old choice
    setState(() => _countries = chosen);
  }

  Future<void> _chooseFields() async {
    final chosen = await _pick(
      title: 'Field',
      allLabel: 'All fields',
      choicesOf: fieldChoices,
      current: _fields,
    );
    if (chosen == null) return;
    setState(() => _fields = chosen);
  }

  void _showOptions() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CatalogScreen(
          countryCodes: _countries.map((c) => c.id).toList(),
          fieldIds: _fields.map((f) => f.id).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/start_background.jpg', fit: BoxFit.cover),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                children: [
                  const Text(
                    'PLGRM',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'university selection platform',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  const Spacer(),
                  const Text(
                    'Vibe. Mode. Life.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: SelectorButton(
                          icon: Icons.location_on_outlined,
                          label: choiceLabel(
                            _countries,
                            empty: 'Country',
                            many: 'countries',
                          ),
                          onTap: _chooseCountries,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SelectorButton(
                          icon: Icons.school_outlined,
                          label: choiceLabel(
                            _fields,
                            empty: 'Field',
                            many: 'fields',
                          ),
                          onTap: _chooseFields,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      onPressed: _showOptions,
                      child: const Text(
                        'Show options',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Text on a picker button: "Country", "Belgium" or "2 countries".
String choiceLabel(
  List<Choice> chosen, {
  required String empty,
  required String many,
}) {
  if (chosen.isEmpty) return empty;
  if (chosen.length == 1) return chosen.first.name;
  return '${chosen.length} $many';
}
