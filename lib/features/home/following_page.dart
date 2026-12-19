import '../catalog/music_catalog.dart';
import '../artists/artist_hub.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../catalog/catalog.dart';
import '../catalog/release_tile.dart';
import '../onboarding/listening_preferences.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_entry_tile.dart';
import '../search/podcast_directory_page.dart';

enum _FollowingFilter {
  all('All', 'Follow artists or podcasts to see their releases here.'),
  music('Music', 'Follow an artist to see their music here.'),
  podcasts('Podcasts', 'Follow a podcast to see its latest episode here.');

  const _FollowingFilter(this.label, this.emptyHint);
  final String label;
  final String emptyHint;
}

class FollowingPage extends ConsumerStatefulWidget {
  const FollowingPage({super.key});

  static const path = '/home/following';

  @override
  ConsumerState<FollowingPage> createState() => _FollowingPageState();
}

class _FollowingPageState extends ConsumerState<FollowingPage> {
  var _filter = _FollowingFilter.all;

  PodcastEpisode? _latestEpisode(PodcastShow show) {
    PodcastEpisode? latest;
    for (final episode in show.episodes) {
      if (latest == null || episode.date.compareTo(latest.date) > 0) {
        latest = episode;
      }
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(listeningPreferencesProvider);
    final releases = _filter == _FollowingFilter.podcasts
        ? const <Release>[]
        : ref
              .watch(musicProvider)
              .tracks
              .where((release) => preferences.artists.contains(release.artist))
              .toList();
    final episodes =
        <PodcastEntry>[
          if (_filter != _FollowingFilter.music)
            for (final show in podcastsForNames(preferences.podcasts.toSet()))
              if (_latestEpisode(show) case final episode?)
                (show: show, episode: episode),
        ]..sort((first, second) {
          final byDate = second.episode.date.compareTo(first.episode.date);
          return byDate == 0
              ? first.episode.title.compareTo(second.episode.title)
              : byDate;
        });

    final heading = Theme.of(context).textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w800);
    final empty = releases.isEmpty && episodes.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Following'),
        actions: [
          IconButton(
            tooltip: 'Release alerts',
            onPressed: () => context.push(alertsPath),
            icon: Badge(
              isLabelVisible: ref.watch(unreadReleasesProvider) > 0,
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
        ],
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        scrolledUnderElevation: 0,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Wrap(
              spacing: 8,
              children: [
                for (final filter in _FollowingFilter.values)
                  ChoiceChip(
                    label: Text(filter.label),
                    selected: _filter == filter,
                    showCheckmark: false,
                    shape: const StadiumBorder(),
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: PageStorageKey(_filter),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                if (empty)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.dynamic_feed_outlined,
                          size: 48,
                          color: SidewaveColors.highlight,
                        ),
                        const SizedBox(height: 14),
                        Text('Nothing here yet', style: heading),
                        const SizedBox(height: 7),
                        Text(
                          _filter.emptyHint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (_filter != _FollowingFilter.podcasts)
                              FilledButton.tonal(
                                onPressed: () => context.go('/search'),
                                child: const Text('Browse music'),
                              ),
                            if (_filter != _FollowingFilter.music)
                              FilledButton.tonal(
                                onPressed: () =>
                                    context.go(PodcastDirectoryPage.path),
                                child: const Text('Browse podcasts'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (releases.isNotEmpty) ...[
                  Semantics(
                    header: true,
                    child: Text('Music releases', style: heading),
                  ),
                  for (final release in releases)
                    ReleaseTile(
                      release: release,
                      onOpen: () => context.push(
                        '${FollowingPage.path}/release/${release.id}',
                      ),
                    ),
                ],
                if (episodes.isNotEmpty) ...[
                  if (releases.isNotEmpty) const SizedBox(height: 18),
                  Semantics(
                    header: true,
                    child: Text('Latest episodes', style: heading),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in episodes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PodcastEntryTile(
                        entry: entry,
                        showDate: true,
                        onTap: () => context.push(
                          '${FollowingPage.path}/show/${entry.show.id}/${entry.episode.id}',
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
