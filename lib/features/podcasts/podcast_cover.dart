import 'package:material_ui/material_ui.dart';

import '../../core/widgets/record_art.dart';
import 'podcast_catalog.dart';

class PodcastCover extends StatelessWidget {
  const PodcastCover({super.key, required this.show});
  final PodcastShow show;
  static const photos = [14, 8, 10, 12, 9, 11, 13, 15];
  @override
  Widget build(BuildContext context) {
    final i = podcastCatalog.indexWhere((s) => s.id == show.id);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox.square(
            dimension: 160,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RecordArt(
                  photo: i < 0 ? null : photos[i % photos.length],
                  color: show.color,
                  radius: 0,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.black45,
                        show.color.withValues(alpha: .17),
                        Colors.black87,
                      ],
                      stops: const [0, .35, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: 11,
                  left: 11,
                  child: Icon(
                    Icons.podcasts_rounded,
                    color: show.color,
                    size: 23,
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 11,
                  child: FittedBox(
                    alignment: Alignment.bottomLeft,
                    fit: BoxFit.scaleDown,
                    child: RichText(
                      text: TextSpan(
                        text: show.name.toUpperCase().replaceAll(' ', '\n'),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w900,
                          height: .91,
                          fontSize: 36,
                          letterSpacing: -1.9,
                          color: i.isEven ? Colors.white : show.color,
                          shadows: const [
                            Shadow(blurRadius: 7, color: Colors.black54),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
