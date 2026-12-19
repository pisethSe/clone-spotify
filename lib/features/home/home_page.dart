import '../spoken/pages.dart';
import '../artists/artist_hub.dart';
import '../community/notifications.dart';
import '../library/playlists.dart';
import '../player/preview_queue_order.dart';
import '../player/queue_actions.dart';
import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../profile/local_profile.dart';
import '../../core/widgets/feature_page.dart' show choose, notice;
import '../onboarding/listening_preferences.dart';
import '../player/preview_player.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';
import 'following_page.dart';
import 'discovery.dart';
import 'discovery_widgets.dart';
import 'radio_pages.dart';

part 'rotation.dart';

enum HomeFilter {
  forYou('All'),
  music('Music'),
  podcasts('Podcasts');

  const HomeFilter(this.label);
  final String label;
}

final homeFilterProvider = NotifierProvider<HomeFilterController, HomeFilter>(
  HomeFilterController.new,
);

class HomeFilterController extends Notifier<HomeFilter> {
  @override
  HomeFilter build() => HomeFilter.forYou;

  void select(HomeFilter filter) => state = filter;
}

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedFilter = ref.watch(homeFilterProvider);
    final preferences = ref.watch(listeningPreferencesProvider);
    final discovery = ref.watch(discoveryProvider);
    // Use the space below the replay shortcuts to suggest other tracks.
    final shortcuts = discovery.recent.take(4).map((r) => r.id).toSet();
    final otherTracks = discovery.home
        .where((r) => !shortcuts.contains(r.id))
        .toList();
    final order = otherTracks.isEmpty ? discovery.home : otherTracks;
    final featured = order.firstOrNull;
    final picks = order.where((r) => preferences.artists.contains(r.artist));
    final suggestions = order.skip(1).toList();
    final hasHidden = ref.watch(hiddenRecommendationsProvider).isNotEmpty;
    final podcastShelves = {
      'Your shows': podcastCatalog
          .where((show) => preferences.podcasts.contains(show.name))
          .toList(),
      'Discover podcasts': podcastCatalog
          .where((show) => !preferences.podcasts.contains(show.name))
          .toList(),
    };
    final showMusic = selectedFilter != HomeFilter.podcasts;
    final showPodcasts = selectedFilter != HomeFilter.music;

    final name = ref.watch(localProfileProvider).displayName.trim();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 4, 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Settings',
                    onPressed: () => context.push('/settings'),
                    icon: CircleAvatar(
                      radius: 16,
                      backgroundColor: SidewaveColors.green,
                      child: Text(
                        name.isEmpty
                            ? 'S'
                            : name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final f in HomeFilter.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(f.label),
                                labelPadding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                ),
                                padding: EdgeInsets.zero,
                                showCheckmark: false,
                                selected: f == selectedFilter,
                                selectedColor: SidewaveColors.green,
                                backgroundColor: const Color(0xff302e30),
                                labelStyle: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: f == selectedFilter
                                      ? Colors.black
                                      : Colors.white,
                                ),
                                onSelected: (_) => ref
                                    .read(homeFilterProvider.notifier)
                                    .select(f),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Following',
                    onPressed: () => context.push(FollowingPage.path),
                    icon: Badge(
                      isLabelVisible: ref.watch(unreadReleasesProvider) > 0,
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        size: 23,
                      ),
                    ),
                  ),
                  const MessageButton(),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: PageStorageKey(selectedFilter),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  if (showMusic) const _RotationShelf(),
                  if (showMusic && discovery.recent.isNotEmpty)
                    RecentShelf(discovery.recent),
                  if (showMusic && hasHidden)
                    const Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(left: 16),
                            child: Text(
                              'Hidden recommendations',
                              style: TextStyle(color: SidewaveColors.muted),
                            ),
                          ),
                        ),
                        ManageHidden(),
                      ],
                    ),
                  if (showMusic && featured == null && hasHidden)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextButton(
                        onPressed: () => ref
                            .read(hiddenRecommendationsProvider.notifier)
                            .restoreAll(),
                        child: const Text('Restore recommendations'),
                      ),
                    ),
                  if (showMusic && featured == null && !hasHidden)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No music is available right now.'),
                    ),
                  if (showMusic && featured != null) ...[
                    DailyCard(discovery),
                    const DiscoveryLink(),
                    if (selectedFilter == HomeFilter.music)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: _FeaturedRelease(
                          release: featured,
                          basedOnPicks: preferences.artists.contains(
                            featured.artist,
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Text(
                          picks.isEmpty
                              ? 'RECOMMENDED FOR YOU'
                              : 'FROM YOUR PICKS',
                          style: TextStyle(
                            fontWeight: picks.isEmpty
                                ? FontWeight.w400
                                : FontWeight.bold,
                            fontSize: picks.isEmpty ? 13 : 12,
                            letterSpacing: picks.isEmpty ? 0 : 1.0,
                            color: SidewaveColors.muted,
                          ),
                        ),
                      ),
                    if (selectedFilter != HomeFilter.music ||
                        suggestions.isNotEmpty)
                      const _SectionHeading('Start listening', compact: true),
                    for (final release
                        in (selectedFilter == HomeFilter.music
                                ? suggestions
                                : order)
                            .take(3))
                      _HomeTrack(release, recommendation: true),
                    const _SectionHeading('Artist mixes'),
                    _MixShelf(discovery.home),
                    ListTile(
                      onTap: () => context.push('/home/listeners/discover'),
                      leading: const Icon(
                        Icons.people_outline_rounded,
                        color: SidewaveColors.highlight,
                      ),
                      title: const Text(
                        'Listener mixes',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Discover playlists from the community',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ],
                  if (selectedFilter == HomeFilter.podcasts)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: SpokenLink(),
                    ),
                  if (showPodcasts)
                    for (final shelf in podcastShelves.entries)
                      if (shelf.value.isNotEmpty) ...[
                        _SectionHeading(shelf.key),
                        _CoverShelf<PodcastShow>(
                          entries: shelf.value,
                          title: (show) => show.name,
                          subtitle: (show) => show.category,
                          artwork: (show, _) => PodcastCover(show: show),
                          onTap: (show) =>
                              context.push('/home/podcast/${show.id}'),
                        ),
                      ],
                  if (showMusic &&
                      order.length >
                          (selectedFilter == HomeFilter.music ? 4 : 3)) ...[
                    const _SectionHeading('Explore more releases'),
                    _CoverShelf<Release>(
                      entries: order
                          .skip(selectedFilter == HomeFilter.music ? 4 : 3)
                          .toList(),
                      title: (release) => release.title,
                      subtitle: (release) => release.artist,
                      artwork: (release, index) => RecordArt(
                        track: release.id,
                        color: release.color,
                        radius: 4,
                      ),
                      onTap: (r) => context.push('/home/release/${r.id}'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeTrack extends ConsumerWidget {
  const _HomeTrack(
    this.release, {
    this.onPlay,
    this.selected = true,
    this.recommendation = false,
    this.reason,
  });
  final bool recommendation;
  final String? reason;
  final bool selected;
  final VoidCallback? onPlay;
  final Release release;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(
      previewPlayerProvider.select(
        (p) => selected && p?.release.id == release.id ? p?.status : null,
      ),
    );
    final active = current == PreviewStatus.playing;
    final saved = ref.watch(
      savedReleasesProvider.select((s) => s.contains(release.id)),
    );
    void toggle() {
      if (onPlay != null) {
        onPlay!();
      } else {
        ref.read(previewPlayerProvider.notifier).toggle(release);
      }
    }

    void open() => context.push('/home/release/${release.id}');
    Future<void> options() async {
      final pick = await choose(
        context,
        release.title,
        [
          active ? 'Pause sample' : 'Play sample',
          saved ? 'Remove from library' : 'Save to library',
          'Play next',
          'Add to queue',
          'View release',
          'View artist',
          if (recommendation) 'Hide recommendation',
        ],
        icons: [
          active ? Icons.pause : Icons.play_arrow,
          saved ? Icons.check_circle : Icons.add_circle_outline,
          Icons.queue_play_next_rounded,
          Icons.playlist_add_rounded,
          Icons.album_outlined,
          Icons.person_outline,
          if (recommendation) Icons.remove_circle_outline,
        ],
      );
      if (!context.mounted) return;
      switch (pick) {
        case 0:
          toggle();
        case 1:
          ref.read(savedReleasesProvider.notifier).toggle(release.id);
        case 2:
        case 3:
          enqueueTrack(context, ref, release, next: pick == 2);
        case 4:
          open();
        case 5:
          final artist = ref
              .read(musicProvider)
              .artists
              .where((a) => a.name == release.artist)
              .firstOrNull;
          if (artist != null) {
            context.push('/home/artist/${artist.id}');
          } else {
            open();
          }
        case 6:
          hideRecommendation(context, ref, release);
      }
    }

    return InkWell(
      onTap: onPlay ?? open,
      onLongPress: options,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 7, 4, 7),
        child: Row(
          children: [
            Tooltip(
              message: '${active ? 'Pause' : 'Play'} ${release.title}',
              child: InkWell(
                onTap: toggle,
                child: SizedBox.square(
                  dimension: 48,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RecordArt(
                        track: release.id,
                        color: release.color,
                        radius: 5,
                      ),
                      if (active || current == PreviewStatus.loading)
                        const ColoredBox(
                          color: Colors.black45,
                          child: Icon(
                            Icons.graphic_eq_rounded,
                            color: SidewaveColors.green,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    release.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: active ? SidewaveColors.green : Colors.white,
                      letterSpacing: -.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reason == null
                        ? release.artist
                        : '${release.artist} · $reason',
                    maxLines: reason == null ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: SidewaveColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (saved)
              const Icon(
                Icons.check_circle,
                color: SidewaveColors.green,
                size: 19,
              ),
            IconButton(
              tooltip: 'Options for ${release.title}',
              onPressed: options,
              icon: const Icon(
                Icons.more_horiz,
                color: SidewaveColors.muted,
                size: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MixShelf extends StatelessWidget {
  const _MixShelf(this.items);
  final List<Release> items;
  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width * .37).clamp(128.0, 184.0);
    return SizedBox(
      height: width + MediaQuery.textScalerOf(context).scale(14) * 2.8 + 9,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 16),
        itemBuilder: (context, index) {
          final release = items[index];
          final related = [
            ...items.skip(index + 1),
            ...items.take(index),
          ].take(3).map((r) => r.artist).join(', ');
          return SizedBox(
            width: width,
            child: InkWell(
              onTap: () => context.push('/home/mix/${release.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: width,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RecordArt(
                            artist: release.artist,
                            color: release.color,
                            radius: 0,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black26,
                                  Colors.transparent,
                                  Colors.black45,
                                ],
                              ),
                            ),
                          ),
                          const Positioned(
                            left: 7,
                            top: 7,
                            child: Icon(
                              Icons.graphic_eq,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                          Positioned(
                            left: 9,
                            bottom: 11,
                            right: 5,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: ColoredBox(
                                color: release.color,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  child: Text(
                                    '${release.artist} Mix',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 13,
                                      letterSpacing: -.45,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            height: 5,
                            child: ColoredBox(color: release.color),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    related,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SidewaveColors.muted,
                      height: 1.24,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.title, {this.compact = false});
  final bool compact;

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, compact ? 3 : 24, 16, compact ? 6 : 14),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 24,
            letterSpacing: -.85,
          ),
        ),
      ),
    );
  }
}

class _FeaturedRelease extends ConsumerWidget {
  const _FeaturedRelease({required this.release, required this.basedOnPicks});

  final Release release;
  final bool basedOnPicks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      previewPlayerProvider.select(
        (preview) => preview?.release.id == release.id ? preview?.status : null,
      ),
    );
    final playing = status == PreviewStatus.playing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final artSize =
            constraints.maxWidth >= 310 &&
                MediaQuery.textScalerOf(context).scale(16) < 23
            ? constraints.maxWidth * .42
            : 0.0;
        return Material(
          borderRadius: BorderRadius.circular(22),
          color: SidewaveColors.panel,
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF362646),
                  Color.lerp(SidewaveColors.panel, release.color, .31)!,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                if (artSize > 0)
                  PositionedDirectional(
                    end: -15,
                    top: 24,
                    child: Transform.rotate(
                      angle: -.19,
                      child: SizedBox.square(
                        dimension: artSize,
                        child: RecordArt(
                          track: release.id,
                          color: release.color,
                          radius: 21,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    16,
                    17,
                    artSize > 0 ? artSize + 1 : 16,
                    14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        basedOnPicks ? 'FROM YOUR PICKS' : 'FEATURED RELEASE',
                        style: const TextStyle(
                          color: SidewaveColors.gold,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 5),
                      InkWell(
                        onTap: () =>
                            context.push('/home/release/${release.id}'),
                        child: Text(
                          release.title,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.02,
                                letterSpacing: -.8,
                              ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        release.artist,
                        style: const TextStyle(color: SidewaveColors.muted),
                      ),
                      const SizedBox(height: 6),
                      FilledButton.icon(
                        onPressed: status == PreviewStatus.loading
                            ? null
                            : () => ref
                                  .read(previewPlayerProvider.notifier)
                                  .toggle(release),
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 19,
                        ),
                        label: Text(playing ? 'Pause sample' : 'Play sample'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(44, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CoverShelf<T> extends StatelessWidget {
  const _CoverShelf({
    required this.entries,
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.onTap,
  });

  final List<T> entries;
  final String Function(T) title;
  final String Function(T) subtitle;
  final Widget Function(T, int) artwork;
  final void Function(T) onTap;

  @override
  Widget build(BuildContext context) {
    final cardWidth = (MediaQuery.sizeOf(context).width * .37).clamp(
      128.0,
      184.0,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final height =
        cardWidth + scaler.scale(14) * 2.6 + scaler.scale(12) * 1.3 + 15;
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: entries.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final entry = entries[index];
          return Semantics(
            button: true,
            child: InkWell(
              onTap: () => onTap(entry),
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: cardWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                      dimension: cardWidth,
                      child: artwork(entry, index),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title(entry),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle(entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.25,
                        color: SidewaveColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ArtistMixPage extends ConsumerWidget {
  const ArtistMixPage(this.track, {super.key});
  const ArtistMixPage.daily({super.key}) : track = null;
  final String? track;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final daily = track == null;
    final discovery = ref.watch(discoveryProvider);
    final hidden = ref.watch(hiddenRecommendationsProvider);
    final tracks = ref
        .watch(musicProvider)
        .tracks
        .where((r) => !hidden.contains(r.id));
    final favorites = ref.watch(listeningPreferencesProvider).artists;
    final sorted = [
      ...tracks.where((t) => favorites.contains(t.artist)),
      ...tracks.where((t) => !favorites.contains(t.artist)),
    ];
    final start = sorted.indexWhere((r) => r.id == track);
    if (daily ? discovery.daily.isEmpty : start < 0) {
      return Scaffold(
        appBar: AppBar(actions: const [ManageHidden()]),
        body: Center(
          child: daily && hidden.isNotEmpty
              ? TextButton(
                  onPressed: () => ref
                      .read(hiddenRecommendationsProvider.notifier)
                      .restoreAll(),
                  child: const Text('Restore recommendations'),
                )
              : const Text('This mix is unavailable.'),
        ),
      );
    }
    final mix = daily
        ? discovery.daily
        : [...sorted.skip(start), ...sorted.take(start)];
    final lead = mix.first;
    final title = daily ? 'Daily Mix' : '${lead.artist} Mix';
    final source = daily ? discovery.source : 'mix:$track';
    final selected = ref.watch(previewQueueOrderProvider).source == source;
    final current = ref.watch(previewPlayerProvider);
    final playing = selected && current?.status == PreviewStatus.playing;
    void play(Release item) {
      if (daily) ref.read(dailySnapshotProvider.notifier).pin(discovery);
      ref
          .read(previewPlayerProvider.notifier)
          .playFrom(item, mix, source: source, title: title);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(daily ? 'Made for you' : title),
        actions: const [ManageHidden()],
        backgroundColor: Color.lerp(Colors.black, lead.color, .38),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(Colors.black, lead.color, .38)!,
              SidewaveColors.canvas,
            ],
            stops: const [0, .62],
          ),
        ),
        child: ListView(
          children: [
            const SizedBox(height: 12),
            Center(
              child: SizedBox.square(
                dimension: 204,
                child: daily
                    ? DailyArt(lead)
                    : RecordArt(
                        artist: lead.artist,
                        color: lead.color,
                        radius: 7,
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 28,
                  letterSpacing: -1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      daily
                          ? 'Updated daily · ${mix.length} ${mix.length == 1 ? 'sample' : 'samples'}'
                          : 'Made for you · ${mix.length} samples',
                      style: const TextStyle(color: SidewaveColors.muted),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Save as playlist',
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () {
                      final playlists = ref.read(playlistsProvider.notifier);
                      final id = playlists.create(title);
                      if (id == null) {
                        notice(context, 'Unable to save another playlist.');
                        return;
                      }
                      playlists.addReleases(id, mix.map((r) => r.id));
                      context.push('/library/playlist/$id');
                    },
                  ),
                  IconButton.filled(
                    tooltip: playing ? 'Pause mix' : 'Play mix',
                    style: IconButton.styleFrom(
                      backgroundColor: SidewaveColors.green,
                      foregroundColor: Colors.black,
                    ),
                    icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 35,
                    ),
                    onPressed: () => play(
                      selected && current != null ? current.release : lead,
                    ),
                  ),
                ],
              ),
            ),
            for (final release in mix)
              _HomeTrack(
                release,
                selected: selected,
                recommendation: daily,
                reason: daily ? discovery.reasons[release.id] : null,
                onPlay: () => play(release),
              ),
          ],
        ),
      ),
    );
  }
}
