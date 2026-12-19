import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/record_art.dart';
import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../catalog/artist_mark.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../events/concerts.dart';
import '../library/playlists.dart';
import '../onboarding/listening_preferences.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import '../search/search_engine.dart';
import 'artist_hub.dart';

const artistSections = [
  'about',
  'alerts',
  'stats',
  'merch',
  'releases',
  'picks',
  'tee',
  'vinyl',
  'wishlist',
];

class ArtistArt extends StatelessWidget {
  const ArtistArt(this.track, {super.key});
  final Release track;
  @override
  Widget build(BuildContext context) =>
      RecordArt(track: track.id, color: track.color, radius: 6);
}

class RankedTrack extends ConsumerWidget {
  const RankedTrack(
    this.hub,
    this.track,
    this.rank, {
    this.origin = 'home',
    this.picks = false,
    super.key,
  });
  final ArtistHub hub;
  final Release track;
  final int rank;
  final String origin;
  final bool picks;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(previewPlayerProvider);
    final on = v?.release.id == track.id;
    final count = hub.audience?.tracks[track.id];
    final personal = hub.plays[track.id] ?? 0;
    final title = picks ? hub.playlistTitle : hub.artist.name;
    final id = 'mix:${picks ? "picks" : "artist"}-${hub.artist.id}';
    final playing =
        on &&
        v?.status == PreviewStatus.playing &&
        ref.watch(previewQueueOrderProvider).source == id;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => ref
                .read(previewPlayerProvider.notifier)
                .playFrom(
                  track,
                  picks ? hub.playlist : hub.ranked,
                  source: id,
                  title: title,
                ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: playing
                        ? const Icon(Icons.graphic_eq, color: accent, size: 18)
                        : label('$rank', size: 14, color: muted),
                  ),
                  SizedBox.square(dimension: 48, child: ArtistArt(track)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label(track.title, color: on ? accent : null),
                        caption(
                          picks
                              ? track.artist
                              : count != null
                              ? '$count plays'
                              : personal > 0
                              ? '$personal by you'
                              : hub.music.media[track.id]?.album ?? track.genre,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        action(
          'Open ${track.title}',
          Icons.chevron_right_rounded,
          () => context.push('/$origin/release/${track.id}'),
        ),
      ],
    );
  }
}

class AlbumRow extends StatelessWidget {
  const AlbumRow(this.hub, this.album, {super.key});
  final ArtistHub hub;
  final AlbumHit album;
  @override
  Widget build(BuildContext context) {
    final day = hub.music.dates[album.id];
    return featureRow(
      album.title,
      art: ArtistArt(album.tracks.first),
      detail: [
        if (day != null) day.substring(0, 4),
        album.kind,
        if (album.tracks.length > 1) '${album.tracks.length} tracks',
      ].join(' · '),
      tap: () => context.push('/search/album/${album.id}'),
    );
  }
}

class ArtistSection extends ConsumerStatefulWidget {
  const ArtistSection(this.id, this.section, {super.key});
  final String id, section;
  @override
  ConsumerState<ArtistSection> createState() => _ArtistSectionState();
}

class _ArtistSectionState extends ConsumerState<ArtistSection> {
  int filter = 0;
  String? size;
  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(artistHubProvider(widget.id));
    if (hub == null) {
      return FeaturePage('Artist', [caption('This artist is unavailable.')]);
    }
    final a = hub.artist;
    final prefs = ref.watch(artistPrefsProvider);
    final settings = ref.read(artistPrefsProvider.notifier);
    final shows = concerts.where((e) => e.artistId == a.id);
    final tint = Color.lerp(panel, a.color, .25)!;
    final followed = ref
        .watch(listeningPreferencesProvider)
        .artists
        .contains(a.name);
    final alerts = followed && prefs.alerts.contains(a.id);
    final saved = prefs.wishlist;
    final signed = ref.watch(accountProvider)?.signedIn == true;
    final section = widget.section;
    void push(String section) => context.push('${hub.base}/$section');
    Widget page(String title, List<Widget> children, {Widget? trailing}) =>
        FeaturePage(
          title,
          children,
          tint: tint,
          fallback: hub.base,
          trailing: trailing,
        );
    Widget title() => featureRow(
      a.name,
      detail: a.genre,
      art: ArtistMark(artist: a, size: 48),
      tap: () => context.push(hub.base),
    );
    Widget storeButton() =>
        action('Wishlist', Icons.favorite_border, () => push('wishlist'));
    switch (section) {
      case 'about':
        return page('About', [
          Center(child: ArtistMark(artist: a, size: 145)),
          space(16),
          label(a.name, size: 30, center: true),
          space(6),
          caption(a.genre, center: true),
          space(18),
          if (hub.verified)
            featureRow(
              'Verified artist',
              art: badge(Icons.verified_rounded),
              detail: 'The Sidewave catalog team marked this demo profile as official.',
            ),
          space(10),
          caption(a.bio),
          space(20),
          featureRow(
            'Listening stats',
            art: badge(Icons.insights),
            tap: () => push('stats'),
          ),
          featureRow(
            'Discography',
            art: badge(Icons.album),
            tap: () => push('releases'),
          ),
          if (shows.isNotEmpty) ...[
            space(14),
            label('Concerts', size: 22),
            for (final e in shows)
              featureRow(
                e.venue.title,
                detail: '${e.shortDate} · ${e.venue.city}',
                tap: () => context.push(e.link),
                art: badge(Icons.calendar_today_outlined),
              ),
          ],
        ]);
      case 'releases':
        final hits = hub.albums.where(
          (e) =>
              filter == 0 ||
              (filter == 1 ? e.kind != 'Single' : e.kind == 'Single'),
        );
        return page('Discography', [
          title(),
          space(12),
          pills(
            ['All', 'Albums & EPs', 'Singles'],
            filter,
            (v) => setState(() => filter = v),
          ),
          space(18),
          label(
            hub.hasPreviews ? 'Available previews' : 'Newest first',
            size: 20,
          ),
          space(8),
          if (hits.isEmpty) caption('No releases here yet.'),
          for (final hit in hits) AlbumRow(hub, hit),
        ]);
      case 'alerts':
        return page('Release alerts', [
          title(),
          space(20),
          label('New music from ${a.name}', size: 24),
          space(10),
          caption(
            'See new albums and singles in Following. The bell on Home shows how many releases you haven’t opened.',
          ),
          SwitchListTile(
            value: alerts,
            contentPadding: EdgeInsets.zero,
            title: label('In-app alerts'),
            subtitle: caption(
              !followed
                  ? 'Switch on to follow ${a.name} too.'
                  : alerts
                  ? 'On for this artist'
                  : 'Off for this artist',
            ),
            onChanged: (_) => settings.bell(a),
          ),
          space(16),
          primary(
            'Open release inbox',
            () => context.push(alertsPath),
            secondary: true,
          ),
          space(20),
          label('Latest releases', size: 20),
          for (final hit in hub.albums.take(3)) AlbumRow(hub, hit),
        ]);
      case 'picks':
        final list = hub.playlist;
        if (list.isEmpty) {
          return page('Artist playlist', [
            caption('This playlist is unavailable.'),
          ]);
        }
        final source = 'mix:picks-${a.id}';
        final v = ref.watch(previewPlayerProvider);
        final selected = ref.watch(previewQueueOrderProvider).source == source;
        final playing = selected && v?.status == PreviewStatus.playing;
        return page('Artist playlist', [
          Center(
            child: SizedBox.square(
              dimension: 178,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: GridView.count(
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  children: [
                    for (int i = 0; i < 4; i++)
                      ArtistArt(list[i % list.length]),
                  ],
                ),
              ),
            ),
          ),
          space(16),
          label(hub.playlistTitle, size: 28, center: true),
          space(5),
          caption('Selected by ${a.name} · ${list.length} songs', center: true),
          space(12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              action('Save as playlist', Icons.playlist_add_rounded, () {
                final ctrl = ref.read(playlistsProvider.notifier);
                final id = ctrl.create(hub.playlistTitle);
                if (id == null) {
                  notice(context, 'Your library is full.');
                  return;
                }
                ctrl.addReleases(id, list.map((t) => t.id));
                context.push('/library/playlist/$id');
              }),
              IconButton.filled(
                tooltip: playing ? 'Pause playlist' : 'Play playlist',
                icon: Icon(playing ? Icons.pause : Icons.play_arrow, size: 40),
                onPressed: () {
                  final start = selected
                      ? list.where((t) => t.id == v?.release.id).firstOrNull
                      : null;
                  ref
                      .read(previewPlayerProvider.notifier)
                      .playFrom(
                        start ?? list.first,
                        list,
                        source: source,
                        title: hub.playlistTitle,
                      );
                },
              ),
              action(
                'Open queue',
                Icons.queue_music,
                () => context.push('/now-playing/queue'),
              ),
            ],
          ),
          space(15),
          for (final (i, t) in list.indexed)
            RankedTrack(hub, t, i + 1, picks: true),
        ]);
      case 'stats':
        final stats = ref.watch(audienceProvider(a.id));
        final maximum = math.max(1, hub.weeks.reduce(math.max));
        return page(
          'Listening stats',
          [
            title(),
            space(20),
            label('Your last 28 days', size: 23),
            space(9),
            label(
              '${hub.total} ${hub.total == 1 ? "play" : "plays"}',
              size: 30,
              color: accent,
            ),
            caption('From your last 200 plays'),
            space(20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, v) in hub.weeks.indexed)
                  Expanded(
                    child: Column(
                      children: [
                        label('$v', size: 14),
                        space(6),
                        FractionallySizedBox(
                          widthFactor: .68,
                          child: Container(
                            height: 4 + 90 * v / maximum,
                            decoration: BoxDecoration(
                              color: i == 3 ? a.color : tonal,
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        ),
                        space(6),
                        label(
                          ['4w', '3w', '2w', '1w'][i],
                          size: 13,
                          color: muted,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            space(10),
            caption('Weekly plays, oldest to newest'),
            space(16),
            if (hub.total > 0)
              for (final r
                  in (hub.tracks
                      .where((t) => hub.plays.containsKey(t.id))
                      .toList()
                    ..sort(
                      (a, b) => hub.plays[b.id]!.compareTo(hub.plays[a.id]!),
                    )))
                featureRow(
                  r.title,
                  art: ArtistArt(r),
                  detail: '${hub.plays[r.id]} by you',
                  tap: () => context.push('/home/release/${r.id}'),
                ),
            const Divider(),
            space(12),
            label('Artist audience', size: 21),
            space(7),
            if (!hub.music.online)
              caption('Connect to Sidewave to see audience totals.')
            else if (stats.isLoading)
              const LinearProgressIndicator()
            else if (stats.hasError)
              caption('Audience totals unavailable. Tap refresh to retry.')
            else if (hub.audience == null)
              caption(
                'Counts appear after three listeners opt in and play this artist in 28 days.',
              )
            else
              caption(
                '${hub.audience!.listeners} listeners · ${hub.audience!.plays} plays in 28 days',
              ),
            space(12),
            if (signed)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: label('Include my plays'),
                subtitle: caption(
                  'Count my recent plays for all artists in group totals. My name stays private.',
                ),
                value: prefs.contribute,
                onChanged: settings.contribute,
              )
            else
              caption(
                'Sign in to choose whether your plays count toward artist totals.',
              ),
          ],
          trailing: action(
            'Refresh stats',
            Icons.refresh,
            () => ref.invalidate(audienceProvider(a.id)),
          ),
        );
      case 'merch':
        return page('Artist store', [
          title(),
          space(15),
          label('Tour collection', size: 24),
          space(8),
          caption('Save favorites for later. Sample prices in USD.'),
          space(16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final kind in ['tee', 'vinyl']) ...[
                if (kind == 'vinyl') const SizedBox(width: 14),
                Expanded(
                  child: InkWell(
                    onTap: () => push(kind),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(aspectRatio: 1, child: MerchArt(hub, kind)),
                        space(10),
                        label(kind == 'tee' ? 'Tour tee' : 'Color vinyl'),
                        space(3),
                        caption(kind == 'tee' ? '\$32' : '\$26'),
                        if (saved.containsKey('${a.id}-$kind'))
                          label('Saved', color: accent, size: 14),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          space(24),
          primary('My wishlist', () => push('wishlist'), secondary: true),
          space(20),
          if (shows.isNotEmpty) label('See ${a.name} live', size: 21),
          for (final e in shows)
            featureRow(
              e.venue.title,
              detail: '${e.shortDate} · ${e.venue.city}',
              art: badge(Icons.local_activity_outlined),
              tap: () => context.push(e.link),
            ),
        ], trailing: storeButton());
      case 'wishlist':
        return page('Wishlist', [
          if (saved.isEmpty) ...[
            space(34),
            const Icon(Icons.favorite_outline, size: 56, color: accent),
            space(18),
            label('No saved merch yet', center: true, size: 23),
            space(12),
            caption(
              'Choose a size or save a record from an artist store.',
              center: true,
            ),
          ],
          for (final e in saved.entries)
            if (productForSku(ref.watch(musicProvider), e.key)
                case final product?)
              featureRow(
                product.title,
                detail:
                    '${product.artist} · ${e.value == "one" ? "Vinyl" : "Size ${e.value}"}',
                art: badge(
                  product.kind == 'tee'
                      ? Icons.checkroom_outlined
                      : Icons.album,
                ),
                end: action(
                  'Remove ${product.artist} ${product.title}',
                  Icons.close,
                  () => settings.wish(e.key, null),
                ),
                tap: () => context.push(product.path),
              ),
          space(20),
          primary('Browse artist store', () => push('merch'), secondary: true),
        ]);
      case 'tee':
      case 'vinyl':
        final tee = section == 'tee';
        final sku = '${a.id}-$section';
        final choice = tee ? (size ?? saved[sku]) : 'one';
        final selected = saved[sku] != null && saved[sku] == choice;
        return page('Merch', [
          Center(
            child: SizedBox.square(
              dimension: 226,
              child: MerchArt(hub, section),
            ),
          ),
          space(20),
          label(tee ? 'Tour tee' : 'Color vinyl', size: 26),
          caption(a.name),
          space(12),
          label(tee ? '\$32 USD' : '\$26 USD', size: 21),
          space(10),
          caption(
            tee
                ? 'Black cotton crew neck with a concert print. Relaxed fit.'
                : 'Limited color pressing with a full-size illustrated sleeve.',
          ),
          if (tee) ...[
            space(16),
            label('Size'),
            space(9),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in sizes)
                  ChoiceChip(
                    label: Text(v),
                    selected: v == choice,
                    onSelected: (_) => setState(() => size = v),
                  ),
              ],
            ),
          ],
          space(18),
          primary(
            selected
                ? 'Remove from wishlist'
                : choice == null
                ? 'Choose a size'
                : saved.containsKey(sku)
                ? 'Update size'
                : 'Save to wishlist',
            choice == null
                ? null
                : () {
                    settings.wish(sku, selected ? null : choice);
                    notice(
                      context,
                      selected ? 'Removed from wishlist' : 'Wishlist updated',
                    );
                  },
          ),
          space(14),
          caption('Demo merchandise. Purchasing is unavailable.', center: true),
        ], trailing: storeButton());
      default:
        return page('Artist', [caption('Unavailable')]);
    }
  }
}

({String title, String artist, String path, String kind})? productForSku(
  MusicCatalog music,
  String sku,
) {
  for (final a in music.artists) {
    for (final k in ['tee', 'vinyl']) {
      if (sku == '${a.id}-$k') {
        return (
          title: k == 'tee' ? 'Tour tee' : 'Color vinyl',
          artist: a.name,
          path: '/home/artist/${a.id}/$k',
          kind: k,
        );
      }
    }
  }
  return null;
}

class MerchArt extends StatelessWidget {
  const MerchArt(this.hub, this.kind, {super.key});
  final ArtistHub hub;
  final String kind;
  @override
  Widget build(BuildContext context) {
    final a = hub.artist;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ColoredBox(
          color: Color.lerp(a.color, Colors.white, .58)!,
          child: FittedBox(
            child: SizedBox.square(
              dimension: 240,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (kind == 'tee') ...[
                    Positioned.fill(child: CustomPaint(painter: _Tee())),
                    Positioned(
                      top: 82,
                      width: 76,
                      height: 84,
                      child: RecordArt(
                        artist: a.name,
                        color: a.color,
                        radius: 0,
                      ),
                    ),
                    Positioned(
                      top: 65,
                      width: 119,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          a.name.toUpperCase(),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: a.color,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 170,
                      child: Text(
                        'TOUR  2027',
                        style: TextStyle(
                          fontSize: 7,
                          letterSpacing: 2,
                          color: a.color,
                        ),
                      ),
                    ),
                  ] else ...[
                    Positioned(
                      right: 10,
                      child: Container(
                        width: 158,
                        height: 158,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: [a.color, tonal, a.color, panel, a.color],
                          ),
                        ),
                        child: const Icon(
                          Icons.album,
                          size: 48,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      width: 148,
                      height: 148,
                      child: hub.albums.isEmpty
                          ? ArtistMark(artist: a, size: 148)
                          : ArtistArt(hub.albums.first.tracks.first),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tee extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    final path = Path()
      ..moveTo(94, 25)
      ..quadraticBezierTo(120, 52, 146, 25)
      ..lineTo(192, 42)
      ..lineTo(225, 97)
      ..lineTo(187, 117)
      ..lineTo(180, 103)
      ..lineTo(184, 215)
      ..lineTo(56, 215)
      ..lineTo(60, 103)
      ..lineTo(53, 117)
      ..lineTo(15, 97)
      ..lineTo(48, 42)
      ..close();
    c.drawShadow(path, Colors.black54, 5, false);
    c.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff131216), Color(0xff2d2b32), Color(0xff17171b)],
        ).createShader(Offset.zero & size),
    );
    c.drawPath(
      Path()
        ..moveTo(88, 28)
        ..quadraticBezierTo(120, 66, 152, 28)
        ..moveTo(57, 207)
        ..lineTo(183, 207),
      Paint()
        ..color = Colors.white12
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Tee old) => false;
}

class ReleaseInbox extends ConsumerWidget {
  const ReleaseInbox({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final news = ref.watch(releaseNewsProvider);
    final prefs = ref.watch(artistPrefsProvider);
    final settings = ref.read(artistPrefsProvider.notifier);
    final artists = ref.watch(musicProvider).artists;
    final follows = ref.watch(listeningPreferencesProvider).artists;
    final unread = ref.watch(unreadReleasesProvider);
    return FeaturePage(
      'Release alerts',
      [
        label(unread > 0 ? '$unread unread' : 'You’re all caught up', size: 24),
        space(10),
        if (news.isEmpty)
          caption('Turn on a bell below to see releases from an artist here.'),
        for (final item in news)
          featureRow(
            item.album.title,
            art: ArtistArt(item.album.tracks.first),
            detail:
                '${item.artist.name} · ${item.album.kind}${item.date.isEmpty ? "" : " · ${item.date}"}',
            tap: () {
              settings.mark([item.album.id]);
              context.push('/search/album/${item.album.id}');
            },
            end: prefs.read.contains(item.album.id)
                ? const Icon(Icons.chevron_right)
                : action(
                    'Mark ${item.album.title} read',
                    Icons.fiber_manual_record,
                    () => settings.mark([item.album.id]),
                  ),
          ),
        const Divider(),
        space(12),
        label('Artist alerts', size: 22),
        space(7),
        caption('Turning on an alert also follows that artist.'),
        for (final a in artists)
          featureRow(
            a.name,
            art: ArtistMark(artist: a, size: 48),
            tap: () => context.push('/home/artist/${a.id}'),
            end: action(
              'Toggle alerts for ${a.name}',
              follows.contains(a.name) && prefs.alerts.contains(a.id)
                  ? Icons.notifications_active
                  : Icons.notifications_none,
              () => settings.bell(a),
            ),
          ),
      ],
      tint: tonal,
      fallback: '/home/following',
      trailing: unread == 0
          ? null
          : action(
              'Mark all read',
              Icons.done_all,
              () => settings.mark(news.map((r) => r.album.id)),
            ),
    );
  }
}
