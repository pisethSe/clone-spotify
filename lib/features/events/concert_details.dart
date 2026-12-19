import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/content_share_sheet.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/artist_mark.dart';
import 'concerts.dart';
import 'concert_widgets.dart';

class ConcertDetails extends ConsumerWidget {
  const ConcertDetails({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = concerts.where((s) => s.id == id).firstOrNull;
    if (show == null) {
      return const ConcertScaffold(
        'Event details',
        children: [Text('This event is unavailable.')],
      );
    }
    final artist = show.artist;
    final venue = show.venue;
    final saved = ref.watch(savedEventsProvider.select((s) => s.contains(id)));
    return ConcertScaffold(
      'Event details',
      tinted: true,
      action: IconButton(
        tooltip: 'Share event',
        icon: const Icon(Icons.ios_share_rounded),
        onPressed: () => showContentShareSheet(
          context,
          heading: 'Share event',
          title: artist.name,
          subtitle: '${show.shortDate} · ${venue.title}',
          artwork: ArtistMark(artist: artist, size: 140),
          accent: artist.color,
          linkRoute: show.link,
          details:
              '${artist.name}\n${show.fullDate} · 8 PM\n${venue.title} · ${venue.city}',
        ),
      ),
      children: [
        ShowPoster(show, large: true),
        ConcertHeading(artist.name, size: 28),
        _InfoTile(
          icon: Icons.calendar_month_outlined,
          title: show.fullDate,
          subtitle: '8 PM · Doors at 7 PM',
        ),
        _InfoTile(
          icon: Icons.location_on_outlined,
          title: venue.title,
          subtitle: '${venue.city}, CA',
          onTap: () => context.push('/search/events/venue/${venue.name}'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: saved
              ? FilledButton.styleFrom(
                  backgroundColor: const Color(0xff463458),
                  foregroundColor: SidewaveColors.highlight,
                )
              : null,
          onPressed: () => ref.read(savedEventsProvider.notifier).toggle(show),
          child: Text(saved ? 'Saved' : 'Save event'),
        ),
        const ConcertHeading('Lineup'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: ArtistMark(artist: artist, size: 48),
          title: Text(
            artist.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(artist.genre),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/search/artist/${artist.id}'),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    onTap: onTap,
    leading: Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: SidewaveColors.panel,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: SidewaveColors.highlight),
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
  );
}

class TourDates extends StatelessWidget {
  const TourDates({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final artist = artistCatalog.where((item) => item.id == id).firstOrNull;
    return ConcertScaffold(
      'Tour dates',
      children: [
        if (artist == null)
          const Text('This artist is unavailable.')
        else ...[
          const SizedBox(height: 26),
          Center(child: ArtistMark(artist: artist, size: 126)),
          Center(child: ConcertHeading(artist.name, size: 26)),
          const ConcertHeading('Upcoming shows'),
          for (final show in concerts.where((item) => item.artistId == id))
            ShowRow(show, showCity: true),
        ],
      ],
    );
  }
}

class VenuePage extends StatelessWidget {
  const VenuePage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final venue = Venue.values.where((v) => v.name == id).firstOrNull;
    return ConcertScaffold(
      'Venue',
      children: [
        if (venue == null)
          const Text('This venue is unavailable.')
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 227,
              child: CustomPaint(
                painter: const _Neighborhood(),
                child: const Center(
                  child: CircleAvatar(
                    backgroundColor: SidewaveColors.highlight,
                    radius: 25,
                    child: Icon(
                      Icons.location_on_outlined,
                      size: 27,
                      color: SidewaveColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ConcertHeading(venue.title, size: 26),
          Text(
            '${venue.district}, ${venue.city}, CA',
            style: const TextStyle(color: SidewaveColors.muted, fontSize: 15),
          ),
          const SizedBox(height: 19),
          const ConcertHeading('Upcoming shows'),
          for (final show in concerts.where((s) => s.venue == venue))
            ShowRow(show),
        ],
      ],
    );
  }
}

class _Neighborhood extends CustomPainter {
  const _Neighborhood();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xff392e48),
    );
    final pen = Paint()
      ..color = const Color(0xff554566)
      ..strokeWidth = 9;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(.33);
    final extent = size.longestSide;
    for (double x = -extent; x < extent; x += 67) {
      canvas.drawLine(Offset(x, -extent), Offset(x, extent), pen);
    }
    for (double y = -extent; y < extent; y += 52) {
      canvas.drawLine(Offset(-extent, y), Offset(extent, y), pen);
    }
  }

  @override
  bool shouldRepaint(_Neighborhood oldDelegate) => false;
}
