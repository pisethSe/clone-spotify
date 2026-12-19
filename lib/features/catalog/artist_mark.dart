import 'package:material_ui/material_ui.dart';

import '../../core/widgets/record_art.dart';
import 'artist_catalog.dart';

class ArtistMark extends StatelessWidget {
  const ArtistMark({super.key, required this.artist, required this.size});

  final Artist artist;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: RecordArt(
        color: artist.color,
        artist: artist.name,
        initials: artist.initials,
        radius: size / 2,
      ),
    );
  }
}
