import 'package:client/features/boards/saved_programs.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail.dart';
import 'package:client/features/catalog/program_detail_screen.dart'
    show housingLabel, modeLabel, moneyLabel, qsLabel, seasonLabel;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// Shown in a column whose program has no value for the row (TZ).
const noData = 'No data';

/// One colour per column; it stays the same on every tab (TZ).
const columnColors = [Color(0xFF1E88E5), Color(0xFFEF6C00), Color(0xFF8E24AA)];

enum CompareTab {
  life('Life'),
  mode('Mode'),
  content('Content'),
  entry('Entry'),
  cost('Cost');

  const CompareTab(this.title);
  final String title;
}

/// One line of the table: a label and one value per column.
class CompareRow {
  const CompareRow(this.label, this.values, {this.numbers});

  final String label;

  /// null = [noData] in that column.
  final List<String?> values;

  /// When set, every column also gets a bar, all on one scale.
  final List<num?>? numbers;
}

/// The rows of [tab] for [programs] (one value per program, same order).
List<CompareRow> compareRows(CompareTab tab, List<ProgramDetail> programs) {
  List<T> each<T>(T Function(ProgramDetail p) pick) => [
    for (final p in programs) pick(p),
  ];
  String? joined(List<String> list) => list.isEmpty ? null : list.join(', ');

  switch (tab) {
    case CompareTab.life:
      return [
        for (final season in const ['winter', 'spring', 'summer', 'autumn'])
          CompareRow(
            seasonLabel(season),
            each((p) {
              final s = p.life.seasons.where((s) => s.name == season);
              return s.isEmpty
                  ? null
                  : '${_number(s.first.avgTempC)} °C · ${s.first.months} mo';
            }),
          ),
        CompareRow('Nature', each((p) => joined(p.life.nature))),
        CompareRow('City type', each((p) => p.life.cityType)),
        CompareRow('Campus', each((p) => p.life.campus)),
        CompareRow('Housing', each((p) => housingLabel(p.life.housing))),
        CompareRow('Vibe', each((p) => p.life.vibe?.title)),
      ];

    case CompareTab.mode:
      CompareRow numeric(
        String label,
        int? Function(ModeInfo m) pick,
        String unit,
      ) {
        final numbers = each((p) => pick(p.mode));
        return CompareRow(label, [
          for (final n in numbers) n == null ? null : '$n $unit',
        ], numbers: numbers);
      }
      return [
        CompareRow(
          'Category',
          each(
            (p) => p.mode.category == null ? null : modeLabel(p.mode.category!),
          ),
        ),
        numeric('Study hours', (m) => m.studyHoursPerWeek, 'h / week'),
        numeric('Holidays', (m) => m.holidaysWeeksPerYear, 'weeks / year'),
        numeric('Duration', (m) => m.durationYears, 'years'),
      ];

    case CompareTab.content:
      return [
        CompareRow('Field', each((p) => p.field.name)),
        CompareRow('Degree', each((p) => p.degree)),
        CompareRow('QS', each((p) => p.qs == null ? null : qsLabel(p.qs!))),
        CompareRow('Alumni', each((p) => joined(p.alumni))),
        CompareRow('Future', each((p) => joined(p.future))),
      ];

    case CompareTab.entry:
      // Every requirement any of the programs has, in first-seen order.
      final labels = <String, String>{};
      for (final p in programs) {
        for (final a in p.admission) {
          labels.putIfAbsent(a.code, () => a.label);
        }
      }
      return [
        for (final MapEntry(key: code, value: label) in labels.entries)
          CompareRow(
            label,
            each((p) {
              final found = p.admission.where((a) => a.code == code);
              if (found.isEmpty) return null;
              return found.first.value ?? 'Required';
            }),
          ),
      ];

    case CompareTab.cost:
      CompareRow money(String label, Money? Function(Cost c) pick) {
        final values = each((p) => pick(p.cost));
        final currencies = {for (final m in values) ?m?.currency};
        return CompareRow(
          label,
          [for (final m in values) m == null ? null : moneyLabel(m)],
          // TZ: no common scale for different currencies, and no
          // conversion yet; such rows show the amounts only.
          numbers: currencies.length == 1
              ? [for (final m in values) m?.amount]
              : null,
        );
      }
      return [
        money('Tuition / year', (c) => c.tuition),
        money('Food & transport', (c) => c.foodTransport),
        money('Housing', (c) => c.housing),
        money('Total / year', (c) => c.total),
      ];
  }
}

/// 3.0 -> "3", 2.5 -> "2.5".
String _number(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

/// Compare 2–3 programs of one board, in columns. Back returns to the board.
class CompareScreen extends StatefulWidget {
  const CompareScreen({
    super.key,
    required this.boardId,
    required this.boardName,
    required this.programIds,
  });

  final int boardId;
  final String boardName;
  final List<int> programIds;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late Future<List<ProgramDetail>> _programs;

  @override
  void initState() {
    super.initState();
    _programs = _load();
  }

  Future<List<ProgramDetail>> _load() =>
      BoardsScope.read(context).api.compare(widget.boardId, widget.programIds);

  void _retry() => setState(() => _programs = _load());

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: CompareTab.values.length,
      // TZ: Life is open first
      initialIndex: CompareTab.life.index,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => Navigator.of(context).pop()),
          title: Text('Compare · ${widget.boardName}'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [for (final tab in CompareTab.values) Tab(text: tab.title)],
          ),
        ),
        body: FutureBuilder<List<ProgramDetail>>(
          future: _programs,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final error = snapshot.error;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        error is http.ClientException
                            ? 'No connection to the server. Try again.'
                            : 'Could not compare:\n$error',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _retry,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final programs = snapshot.data!;
            return Column(
              children: [
                _ColumnsHeader(programs: programs),
                const Divider(height: 1),
                Expanded(
                  child: TabBarView(
                    children: [
                      for (final tab in CompareTab.values)
                        _TabTable(rows: compareRows(tab, programs)),
                    ],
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

/// Photo, university, program and the column's colour mark.
class _ColumnsHeader extends StatelessWidget {
  const _ColumnsHeader({required this.programs});

  final List<ProgramDetail> programs;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, p) in programs.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: p.photos.isEmpty
                            ? const ColoredBox(
                                color: Color(0xFFE0E0E0),
                                child: Icon(Icons.school_outlined),
                              )
                            : Image.network(
                                p.photos.first,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    const ColoredBox(color: Color(0xFFE0E0E0)),
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 4,
                      width: 32,
                      decoration: BoxDecoration(
                        color: columnColors[i],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p.university.name,
                      style: text.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      p.programName,
                      style: text.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

class _TabTable extends StatelessWidget {
  const _TabTable({required this.rows});

  final List<CompareRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Center(child: Text(noData));
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [for (final row in rows) _RowView(row: row)],
    );
  }
}

/// The label across the width, then one cell per column.
class _RowView extends StatelessWidget {
  const _RowView({required this.row});

  final CompareRow row;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final numbers = row.numbers;
    // One scale for the whole row: the biggest value is a full bar.
    final known = [for (final n in numbers ?? const <num?>[]) ?n];
    final max = known.isEmpty ? 0 : known.reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(row.label, style: text.labelLarge),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, value) in row.values.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value ?? noData,
                          style: value == null
                              ? text.bodyMedium?.copyWith(color: Colors.grey)
                              : text.bodyMedium,
                        ),
                        if (numbers != null && numbers[i] != null && max > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: numbers[i]! / max,
                                minHeight: 6,
                                color: columnColors[i],
                                backgroundColor: const Color(0xFFEEEEEE),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 16),
        ],
      ),
    );
  }
}
