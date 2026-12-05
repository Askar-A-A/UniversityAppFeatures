import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full card of one university–program pair.
///
/// [programIds] is the order of the current result list and [index] is the
/// position of this card in it; "Next university" opens the one after it.
class ProgramDetailScreen extends StatefulWidget {
  const ProgramDetailScreen({
    super.key,
    required this.programIds,
    required this.index,
  });

  final List<int> programIds;
  final int index;

  int get programId => programIds[index];
  bool get isLast => index >= programIds.length - 1;

  @override
  State<ProgramDetailScreen> createState() => _ProgramDetailScreenState();
}

class _ProgramDetailScreenState extends State<ProgramDetailScreen> {
  // Not final: "Try again" replaces it with a new request.
  late Future<ProgramDetail> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = fetchProgramDetail(widget.programId);
  }

  void _retry() {
    // A block body, not "=>": setState must not get a Future back.
    setState(() {
      _detailFuture = fetchProgramDetail(widget.programId);
    });
  }

  /// Replaces this card with the next one, so Back still returns to the list.
  void _openNext() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => ProgramDetailScreen(
          programIds: widget.programIds,
          index: widget.index + 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: FutureBuilder<ProgramDetail>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _LoadError(error: snapshot.error, onRetry: _retry);
          }
          final detail = snapshot.data!;
          final cost = detail.cost;
          return ListView(
            children: [
              _Gallery(photos: detail.photos),
              _Header(detail: detail),
              _LifeSection(life: detail.life),
              if (hasAnyMode(detail.mode)) _ModeSection(mode: detail.mode),
              if (detail.alumni.isNotEmpty)
                _ChipsSection(title: 'Notable alumni', items: detail.alumni),
              if (detail.future.isNotEmpty)
                _ChipsSection(title: 'Future', items: detail.future),
              if (detail.admission.isNotEmpty)
                _AdmissionSection(items: detail.admission),
              if (cost.total != null ||
                  cost.tuition != null ||
                  cost.foodTransport != null ||
                  cost.housing != null)
                _CostSection(
                  tuition: cost.tuition,
                  foodTransport: cost.foodTransport,
                  housing: cost.housing,
                  total: cost.total,
                ),
              _Actions(
                detail: detail,
                isLast: widget.isLast,
                onNext: _openNext,
                onBackToResults: () => Navigator.of(context).pop(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Error message with a button that repeats the same request.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Could not load the program:\n$error',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

/// Photos swiped sideways; dots show which one is active.
class _Gallery extends StatefulWidget {
  const _Gallery({required this.photos});

  final List<String> photos;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: Color(0xFFE0E0E0),
      child: Center(child: Icon(Icons.school_outlined, size: 48)),
    );
    final photos = widget.photos;
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: photos.isEmpty
          ? placeholder
          : Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  itemCount: photos.length,
                  onPageChanged: (page) => setState(() => _page = page),
                  itemBuilder: (context, index) => Image.network(
                    photos[index],
                    fit: BoxFit.cover,
                    // No internet or a broken link: show the placeholder.
                    errorBuilder: (context, error, stackTrace) => placeholder,
                  ),
                ),
                if (photos.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < photos.length; i++)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == _page
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Which university, which program, where the campus is, and QS.
class _Header extends StatelessWidget {
  const _Header({required this.detail});

  final ProgramDetail detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final qs = detail.qs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(detail.university.name, style: text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            [detail.programName, ?detail.degree].join(' · '),
            style: text.titleMedium,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 18),
              const SizedBox(width: 4),
              Expanded(child: Text('${detail.city}, ${detail.country.name}')),
            ],
          ),
          // Show the QS line only when the program has a ranking.
          if (qs != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.emoji_events_outlined, size: 18),
                const SizedBox(width: 4),
                Expanded(child: Text(qsLabel(qs))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "QS #25 · Economics 2026" or "QS 51–100 · Economics 2026".
String qsLabel(Qs qs) {
  final place = qs.rankMin == qs.rankMax
      ? '#${qs.rankMin}'
      : '${qs.rankMin}–${qs.rankMax}';
  final about = [?qs.subject, ?qs.year?.toString()].join(' ');
  return about.isEmpty ? 'QS $place' : 'QS $place · $about';
}

/// Same frame for every section: a line, a title (+ optional badge), content.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.badge});

  final String title;
  final Widget child;

  /// Shown right after the title, e.g. the Mode rating.
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final badge = this.badge;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Row(
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (badge != null) ...[const SizedBox(width: 10), badge],
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// Name on the left, value on the right. Used by several sections.
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold ? const TextStyle(fontWeight: FontWeight.bold) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Life

class _LifeSection extends StatelessWidget {
  const _LifeSection({required this.life});

  final Life life;

  @override
  Widget build(BuildContext context) {
    final vibe = life.vibe;
    final housing = housingLabel(life.housing);
    return _Section(
      title: 'Life',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (life.seasons.isNotEmpty) ...[
            const Text('Seasons'),
            const SizedBox(height: 6),
            _SeasonsBar(seasons: life.seasons),
            const SizedBox(height: 12),
          ],
          if (life.nature.isNotEmpty) ...[
            const Text('Nature'),
            const SizedBox(height: 6),
            _Chips(items: life.nature),
            const SizedBox(height: 8),
          ],
          if (life.cityType != null)
            _InfoRow(label: 'City type', value: life.cityType!),
          if (life.campus != null)
            _InfoRow(label: 'Campus', value: life.campus!),
          if (housing != null) _InfoRow(label: 'Housing', value: housing),
          if (vibe != null) _VibeRow(vibe: vibe),
        ],
      ),
    );
  }
}

/// One bar split by season; width = months, colour = temperature.
class _SeasonsBar extends StatelessWidget {
  const _SeasonsBar({required this.seasons});

  final List<Season> seasons;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          for (final season in seasons)
            Expanded(
              flex: season.months, // 3 months = 3 parts of the width
              child: Container(
                height: 56,
                color: temperatureColor(season.avgTempC),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      seasonLabel(season.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    Text(
                      '${season.avgTempC.round()}°C · ${season.months} mo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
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

/// Film that shows the place's atmosphere; opens IMDb if there is a link.
class _VibeRow extends StatelessWidget {
  const _VibeRow({required this.vibe});

  final Vibe vibe;

  @override
  Widget build(BuildContext context) {
    final url = vibe.imdbUrl;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Expanded(child: Text('Vibe')),
          if (url == null)
            Text(vibe.title)
          else
            TextButton.icon(
              onPressed: () => openLink(context, url),
              icon: const Icon(Icons.movie_outlined, size: 18),
              label: Text(vibe.title),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Mode

class _ModeSection extends StatelessWidget {
  const _ModeSection({required this.mode});

  final ModeInfo mode;

  @override
  Widget build(BuildContext context) {
    final category = mode.category;
    return _Section(
      title: 'Mode',
      // TZ: the rating stands right after the word Mode, in its own colour.
      badge: category == null ? null : _ModeBadge(category: category),
      child: Column(
        children: [
          _InfoRow(
            label: 'Study hours',
            value: unitLabel(mode.studyHoursPerWeek, 'h / week'),
          ),
          _InfoRow(
            label: 'Holidays',
            value: unitLabel(mode.holidaysWeeksPerYear, 'weeks / year'),
          ),
          _InfoRow(
            label: 'Duration',
            value: unitLabel(mode.durationYears, 'years'),
          ),
        ],
      ),
    );
  }
}

class _ModeBadge extends StatelessWidget {
  const _ModeBadge({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: modeColor(category),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        modeLabel(category),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ------------------------------------------------- Alumni, Future, chips

class _ChipsSection extends StatelessWidget {
  const _ChipsSection({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: title,
      child: _Chips(items: items),
    );
  }
}

/// Short labels that wrap onto the next line when they don't fit.
class _Chips extends StatelessWidget {
  const _Chips({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [for (final item in items) Chip(label: Text(item))],
    );
  }
}

// ----------------------------------------------------------- Admission

class _AdmissionSection extends StatelessWidget {
  const _AdmissionSection({required this.items});

  final List<AdmissionItem> items;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'Admission',
      child: Column(
        children: [
          for (final item in items)
            _InfoRow(label: item.label, value: item.value ?? '—'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Cost

class _CostSection extends StatelessWidget {
  const _CostSection({
    required this.tuition,
    required this.foodTransport,
    required this.housing,
    required this.total,
  });

  final Money? tuition;
  final Money? foodTransport;
  final Money? housing;
  final Money? total;

  @override
  Widget build(BuildContext context) {
    // Always four lines, so no loop: each line is written out.
    return _Section(
      title: 'Cost',
      child: Column(
        children: [
          _InfoRow(label: 'Tuition', value: moneyLabel(tuition)),
          _InfoRow(label: 'Food & transport', value: moneyLabel(foodTransport)),
          _InfoRow(label: 'Housing', value: moneyLabel(housing)),
          const Divider(),
          _InfoRow(label: 'Cost / year', value: moneyLabel(total), bold: true),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- Actions

/// Buttons at the bottom of the card: Next university, Share, Apply.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.detail,
    required this.isLast,
    required this.onNext,
    required this.onBackToResults,
  });

  final ProgramDetail detail;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onBackToResults;

  @override
  Widget build(BuildContext context) {
    final applyUrl = detail.applyUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: 8),
          // On the last card there is no "next": offer the results instead.
          FilledButton(
            onPressed: isLast ? onBackToResults : onNext,
            child: Text(isLast ? 'Back to results' : 'Next university'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(text: shareText(detail)),
                  ),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share'),
                ),
              ),
              if (applyUrl != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openLink(context, applyUrl),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Apply'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- Helpers

/// Opens a web page in the browser; tells the user if it did not work.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.tryParse(url);
  final opened =
      uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened) {
    messenger.showSnackBar(SnackBar(content: Text('Could not open $url')));
  }
}

/// Text sent by Share: university, program, place and the best link we have.
String shareText(ProgramDetail detail) {
  final link = detail.applyUrl ?? detail.university.website;
  return [
    '${detail.university.name} — '
        '${[detail.programName, ?detail.degree].join(' ')}',
    '${detail.city}, ${detail.country.name}',
    ?link,
  ].join('\n');
}

/// "13800 EUR", or "—" when the amount is unknown.
String moneyLabel(Money? money) {
  if (money == null) return '—';
  return '${money.amount} ${money.currency}';
}

/// "25 h / week", or "—" when the number is unknown.
String unitLabel(int? value, String unit) {
  return value == null ? '—' : '$value $unit';
}

/// True when the Mode section has at least one known value.
bool hasAnyMode(ModeInfo mode) {
  return mode.category != null ||
      mode.studyHoursPerWeek != null ||
      mode.holidaysWeeksPerYear != null ||
      mode.durationYears != null;
}

/// "balanced" -> "Balanced".
String modeLabel(String category) {
  if (category.isEmpty) return category;
  return category[0].toUpperCase() + category.substring(1);
}

/// Calm to intense: green, amber, red. Unknown values get grey.
Color modeColor(String category) {
  return switch (category) {
    'smooth' => const Color(0xFF2E7D32),
    'balanced' => const Color(0xFFEF8F00),
    'focused' => const Color(0xFFC62828),
    _ => const Color(0xFF757575),
  };
}

/// "winter" -> "Winter".
String seasonLabel(String name) => modeLabel(name);

/// Cold blue at -10 °C to warm orange at 30 °C.
Color temperatureColor(double celsius) {
  final t = ((celsius + 10) / 40).clamp(0.0, 1.0);
  return Color.lerp(const Color(0xFF90CAF9), const Color(0xFFFFB74D), t)!;
}

/// "guaranteed" -> "Guaranteed"; null when unknown, so the row is hidden.
String? housingLabel(String? housing) {
  return switch (housing) {
    'guaranteed' => 'Guaranteed',
    'not_guaranteed' => 'Not guaranteed',
    _ => null,
  };
}
