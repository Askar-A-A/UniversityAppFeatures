import 'package:material_ui/material_ui.dart';

/// Photos swiped sideways; dots show which one is active.
/// Fills all the space its parent gives it.
class PhotoGallery extends StatefulWidget {
  const PhotoGallery({super.key, required this.photos});

  final List<String> photos;

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: Color(0xFFE0E0E0),
      child: Center(child: Icon(Icons.school_outlined, size: 48)),
    );
    final photos = widget.photos;
    if (photos.isEmpty) return placeholder;
    return Stack(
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
            top: 12,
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
    );
  }
}
