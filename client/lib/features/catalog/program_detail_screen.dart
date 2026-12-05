import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail.dart';
import 'package:material_ui/material_ui.dart';

/// Full card of one university–program pair.
/// For now: the header (photo, program, university, place, QS).
class ProgramDetailScreen extends StatefulWidget {
  const ProgramDetailScreen({super.key, required this.programId});

  final int programId;

  @override
  State<ProgramDetailScreen> createState() => _ProgramDetailScreenState();
}

class _ProgramDetailScreenState extends State<ProgramDetailScreen> {
  late final Future<ProgramDetail> _detailFuture;

  @override
  void initState() {
    super.initState();
    _detailFuture = fetchProgramDetail(widget.programId);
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
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load the program:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final detail = snapshot.data!;
          return ListView(
            children: [
              _CoverPhoto(photos: detail.photos),
              _Header(detail: detail),
              // Life, Mode, Admission, Cost come in the next step.
            ],
          );
        },
      ),
    );
  }
}

/// First photo of the program, or a grey placeholder.
class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.photos});

  final List<String> photos;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: Color(0xFFE0E0E0),
      child: Center(child: Icon(Icons.school_outlined, size: 48)),
    );
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: photos.isEmpty
          ? placeholder
          : Image.network(
              photos.first,
              fit: BoxFit.cover,
              // No internet or a broken link: show the placeholder instead.
              errorBuilder: (context, error, stackTrace) => placeholder,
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
