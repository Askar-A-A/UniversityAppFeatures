import 'package:client/features/catalog/catalog_query.dart';
import 'package:client/features/catalog/program_detail_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Extra filters: Mode, cost, IELTS, SAT.
/// Closes with the new query on Apply / Reset, or null when dismissed.
class FiltersSheet extends StatefulWidget {
  const FiltersSheet({super.key, required this.query});

  final CatalogQuery query;

  @override
  State<FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<FiltersSheet> {
  final _formKey = GlobalKey<FormState>();
  String? _mode;
  late CostType _costType;
  late final TextEditingController _cost;
  late final TextEditingController _ielts;
  late final TextEditingController _sat;

  @override
  void initState() {
    super.initState();
    final q = widget.query;
    _mode = q.mode;
    _costType = q.costType;
    _cost = TextEditingController(text: q.costMax?.toString() ?? '');
    _ielts = TextEditingController(text: q.ielts?.toString() ?? '');
    _sat = TextEditingController(text: q.sat?.toString() ?? '');
  }

  @override
  void dispose() {
    _cost.dispose();
    _ielts.dispose();
    _sat.dispose();
    super.dispose();
  }

  void _apply() {
    if (!_formKey.currentState!.validate()) return;
    final q = widget.query;
    Navigator.of(context).pop(
      CatalogQuery(
        countryCodes: q.countryCodes,
        fieldIds: q.fieldIds,
        sort: q.sort,
        mode: _mode,
        costMax: int.tryParse(_cost.text.trim()),
        costType: _costType,
        ielts: double.tryParse(_ielts.text.trim().replaceAll(',', '.')),
        sat: int.tryParse(_sat.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium;
    return SafeArea(
      child: Padding(
        // Keeps the fields above the keyboard.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filters',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(widget.query.withoutFilters()),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Mode', style: title),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Any'),
                      selected: _mode == null,
                      onSelected: (_) => setState(() => _mode = null),
                    ),
                    for (final m in ['smooth', 'balanced', 'focused'])
                      ChoiceChip(
                        label: Text(modeLabel(m)),
                        selected: _mode == m,
                        onSelected: (_) => setState(() => _mode = m),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Cost per year', style: title),
                const SizedBox(height: 8),
                SegmentedButton<CostType>(
                  segments: [
                    for (final t in CostType.values)
                      ButtonSegment(value: t, label: Text(t.label)),
                  ],
                  selected: {_costType},
                  onSelectionChanged: (s) =>
                      setState(() => _costType = s.first),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _cost,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Maximum',
                    // Server compares bare numbers for now (no conversion).
                    helperText: "In each program's own currency",
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => checkWholeNumber(v, min: 0),
                ),
                const SizedBox(height: 20),
                Text('My scores', style: title),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ielts,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'IELTS',
                          hintText: '0–9',
                          border: OutlineInputBorder(),
                        ),
                        validator: checkIelts,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _sat,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'SAT',
                          hintText: '400–1600',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            checkWholeNumber(v, min: 400, max: 1600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: _apply, child: const Text('Apply')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// null = OK (empty also OK: no filter), otherwise the error text.
String? checkWholeNumber(String? text, {required int min, int? max}) {
  final t = text?.trim() ?? '';
  if (t.isEmpty) return null;
  final n = int.tryParse(t);
  if (n == null) return 'Whole number';
  if (n < min || (max != null && n > max)) {
    return max == null ? 'At least $min' : '$min–$max';
  }
  return null;
}

/// IELTS goes from 0 to 9 in steps of 0.5.
String? checkIelts(String? text) {
  final t = text?.trim().replaceAll(',', '.') ?? '';
  if (t.isEmpty) return null;
  final n = double.tryParse(t);
  if (n == null || n < 0 || n > 9 || (n * 2) != (n * 2).roundToDouble()) {
    return '0–9, step 0.5';
  }
  return null;
}

/// Sorting: closes with the chosen order (or null = server default).
class SortSheet extends StatelessWidget {
  const SortSheet({super.key, required this.current});

  final SortOption? current;

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, SortOption? value) => ListTile(
      title: Text(label),
      trailing: value == current ? const Icon(Icons.check) : null,
      // A record, so "default" (null) differs from "closed" (no result).
      onTap: () => Navigator.of(context).pop((value,)),
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Sorting',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          tile('Default', null),
          for (final option in SortOption.values) tile(option.label, option),
        ],
      ),
    );
  }
}
