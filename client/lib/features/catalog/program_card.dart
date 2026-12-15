import 'package:client/features/boards/bookmark_button.dart';
import 'package:client/features/catalog/photo_gallery.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail_screen.dart';
import 'package:material_ui/material_ui.dart';

/// One pair in the result list, full height: photos in the background,
/// the main facts on top of them and "View details" at the bottom.
class ProgramCard extends StatelessWidget {
  const ProgramCard({super.key, required this.program, required this.onOpen});

  final Program program;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final qs = program.qs;
    final vibe = program.vibe;
    final mode = program.mode;
    const white = TextStyle(color: Colors.white);
    return Stack(
      fit: StackFit.expand,
      children: [
        PhotoGallery(photos: program.photos),
        // Dark gradient under the text so it is readable on any photo.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.35, 1],
                colors: [Colors.transparent, Color(0xDD000000)],
              ),
            ),
          ),
        ),
        // Bookmark in the top right corner, on a dark circle for contrast.
        Positioned(
          top: 8,
          right: 8,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0x66000000),
              shape: BoxShape.circle,
            ),
            child: BookmarkButton(programId: program.id, color: Colors.white),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (qs != null) _Pill(text: qsLabel(qs)),
              const SizedBox(height: 8),
              Text(
                program.university.name,
                style: white.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                [program.programName, ?program.degree].join(' · '),
                style: white.copyWith(fontSize: 16),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text('${program.city}, ${program.countryName}', style: white),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (vibe != null) _Pill(text: 'Vibe: ${vibe.title}'),
                  if (mode != null) ModeBadge(category: mode),
                  _Pill(
                    text: 'Cost / year: ${moneyLabel(program.costPerYear)}',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onOpen,
                  child: const Text('View details'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Small half-transparent label on top of a photo.
class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white)),
    );
  }
}
