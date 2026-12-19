import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../../core/widgets/content_share_sheet.dart';
import '../../core/widgets/record_art.dart';
import '../artists/artist_hub.dart';
import '../artists/artist_pages.dart';
import '../home/radio.dart';
import '../home/radio_pages.dart';
import '../onboarding/listening_preferences.dart';
import '../player/preview_player.dart';
import 'artist_mark.dart';

class ArtistPage extends ConsumerWidget {
  const ArtistPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(artistHubProvider(id));
    final origin = GoRouterState.of(context).uri.pathSegments.first;
    void goBack() => context.canPop() ? context.pop() : context.go('/$origin');
    if (hub == null) {
      return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: goBack)),
        body: const Center(child: Text('This artist is unavailable.')),
      );
    }
    final a = hub.artist;
    final followed = ref.watch(
      listeningPreferencesProvider.select((p) => p.artists.contains(a.name)),
    );
    final alerts =
        followed && ref.watch(artistPrefsProvider).alerts.contains(id);
    final v = ref.watch(previewPlayerProvider);
    final current = v?.release.artist == a.name;
    final playing = current && v?.status == PreviewStatus.playing;
    final loading = current && v?.status == PreviewStatus.loading;
    final failed = current && v?.status == PreviewStatus.unavailable;
    final sample = current ? v?.release : hub.ranked.firstOrNull;
    final tint = Color.lerp(panel, a.color, .32)!;
    void push(String route) => context.push('/$origin/artist/$id/$route');
    void play() {
      if (sample == null) return;
      final player = ref.read(previewPlayerProvider.notifier);
      if (current) {
        player.toggle(sample);
      } else {
        player.playFrom(
          sample,
          hub.ranked,
          source: 'mix:artist-$id',
          title: a.name,
        );
      }
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: Color.lerp(panel, a.color, .14),
            expandedHeight: 245,
            leading: BackButton(onPressed: goBack),
            actions: [
              if (sample != null)
                action(
                  'Artist radio',
                  Icons.radio_rounded,
                  () =>
                      context.push(stationPath(StationKind.artist, sample.id)),
                ),
              if (!hub.hasPreviews)
                action(
                  'Artist story',
                  Icons.auto_stories_outlined,
                  () => context.push('/story?creator=$id'),
                ),
              action(
                'Share artist',
                Icons.ios_share_rounded,
                () => showContentShareSheet(
                  context,
                  heading: 'Share artist',
                  title: a.name,
                  subtitle: 'Artist · ${a.genre}',
                  artwork: ArtistMark(artist: a, size: 140),
                  accent: a.color,
                  details: '${a.name}\nArtist · ${a.genre}',
                  linkRoute: hub.base,
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  RecordArt(
                    color: a.color,
                    artist: a.name,
                    radius: 0,
                    alignment: const Alignment(0, -.36),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black54,
                          Colors.transparent,
                          Colors.transparent,
                          tint.withValues(alpha: .62),
                          tint,
                        ],
                        stops: const [0, .27, .62, .9, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [tint, const Color(0xff141215)],
                  stops: const [0, .32],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hub.verified)
                      InkWell(
                        onTap: () => push('about'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              size: 19,
                              color: Color(0xff71c6ff),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: label(
                                'Verified artist',
                                size: 13,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    space(3),
                    Semantics(
                      header: true,
                      child: label(a.name, size: 39, weight: FontWeight.w900),
                    ),
                    space(4),
                    caption(
                      hub.audience == null
                          ? a.genre
                          : '${a.genre} · ${hub.audience!.listeners} listeners in 28 days',
                    ),
                    space(10),
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Semantics(
                              toggled: followed,
                              child: OutlinedButton(
                                onPressed: () => ref
                                    .read(listeningPreferencesProvider.notifier)
                                    .toggleArtist(a.name),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(44, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                child: Text(
                                  followed ? 'Following' : 'Follow artist',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ),
                        action(
                          alerts
                              ? 'Manage release alerts'
                              : 'Get release alerts',
                          alerts
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_none,
                          () => push('alerts'),
                        ),
                        const SizedBox(width: 8),
                        if (sample != null)
                          IconButton.filled(
                            tooltip: playing
                                ? 'Pause sample'
                                : loading
                                ? 'Loading preview'
                                : failed
                                ? 'Retry preview'
                                : 'Play sample',
                            onPressed: loading ? null : play,
                            icon: Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 34,
                            ),
                            style: IconButton.styleFrom(
                              fixedSize: const Size.square(52),
                            ),
                          ),
                      ],
                    ),
                    if (failed)
                      caption('Couldn’t play this sample. Try again.'),
                    space(14),
                    if (hub.hasPreviews)
                      pills(['Music', 'Releases', 'Stats'], 0, (i) {
                        if (i == 1) push('releases');
                        if (i == 2) push('stats');
                      }, compact: true)
                    else
                      pills(
                        ['Music', 'Playlists', 'Events', 'Merch', 'Stats'],
                        0,
                        (i) {
                          if (i == 2) {
                            context.push('/search/events/tour/$id');
                          } else if (i != 0) {
                            push(['', 'picks', '', 'merch', 'stats'][i]);
                          }
                        },
                        compact: true,
                      ),
                    space(20),
                    if (hub.ranked.isNotEmpty) ...[
                      label(hub.rankingLabel, size: 22),
                      space(7),
                      for (final (i, t)
                          in hub.ranked
                              .take(hub.hasPreviews ? hub.ranked.length : 5)
                              .indexed)
                        RankedTrack(hub, t, i + 1, origin: origin),
                    ],
                    space(12),
                    Row(
                      children: [
                        Expanded(child: label('Releases', size: 22)),
                        action(
                          'Discography',
                          Icons.arrow_forward_rounded,
                          () => push('releases'),
                        ),
                      ],
                    ),
                    if (hub.albums.isEmpty) caption('No releases available.'),
                    for (final album in hub.albums.take(2))
                      AlbumRow(hub, album),
                    space(14),
                    primary(
                      'See discography',
                      () => push('releases'),
                      secondary: true,
                    ),
                    if (hub.playlist.isNotEmpty) ...[
                      space(18),
                      label('Artist playlist', size: 22),
                      featureRow(
                        hub.playlistTitle,
                        art: ArtistArt(hub.playlist.first),
                        detail: 'Selected by ${a.name}',
                        tap: () => push('picks'),
                      ),
                    ],
                    space(10),
                    featureRow(
                      'Similar artists',
                      art: badge(Icons.groups_outlined),
                      tap: () => push('similar'),
                    ),
                    if (!hub.hasPreviews) ...[
                      featureRow(
                        'Tour dates',
                        art: badge(Icons.calendar_month_outlined),
                        tap: () => context.push('/search/events/tour/$id'),
                      ),
                      featureRow(
                        'Artist store',
                        art: badge(Icons.shopping_bag_outlined),
                        tap: () => push('merch'),
                      ),
                    ],
                    featureRow(
                      'Listening stats',
                      art: badge(Icons.bar_chart_rounded),
                      tap: () => push('stats'),
                    ),
                    space(12),
                    label('About', size: 22),
                    space(8),
                    caption(a.bio),
                    space(6),
                    TextButton(
                      onPressed: () => push('about'),
                      child: const Text('View profile'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
