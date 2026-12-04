import 'package:client/features/catalog/catalog_options.dart';
import 'package:client/features/catalog/catalog_screen.dart';
import 'package:client/features/start/country_sheet.dart';
import 'package:client/features/start/selector_button.dart';
import 'package:material_ui/material_ui.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  /// Chosen countries. Empty = all countries.
  List<Country> _countries = [];

  String get _countryLabel {
    if (_countries.isEmpty) return 'Country';
    if (_countries.length == 1) return _countries.first.name;
    return '${_countries.length} countries';
  }

  Future<void> _chooseCountries() async {
    final chosen = await showModalBottomSheet<List<Country>>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          CountrySheet(initialCodes: _countries.map((c) => c.code).toSet()),
    );
    if (chosen == null) return; // closed without Done: keep the old choice
    setState(() => _countries = chosen);
  }

  void _showOptions() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            CatalogScreen(countryCodes: _countries.map((c) => c.code).toList()),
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
                          label: _countryLabel,
                          onTap: _chooseCountries,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: SelectorButton(
                          icon: Icons.school_outlined,
                          label: 'Field',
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
