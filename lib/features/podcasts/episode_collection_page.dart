import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../home/home_page.dart';
import '../onboarding/listening_preferences.dart';
import 'podcast_catalog.dart';
import 'podcast_entry_tile.dart';
import 'saved_episodes.dart';

enum EpisodeCollection {
  newEpisodes(
    'new-episodes',
    'New episodes',
    'Latest from shows you follow',
    Icons.notifications_none_rounded,
  ),
  saved(
    'saved-episodes',
    'Saved episodes',
    'Episodes you’ve bookmarked',
    Icons.bookmark_border_rounded,
  );

  const EpisodeCollection(this.segment, this.title, this.subtitle, this.icon);

  final String segment;
  final String title;
  final String subtitle;
  final IconData icon;

  String get path => '/library/podcasts/$segment';
  String showPath(String showId) => '$path/show/$showId';
}

class EpisodeCollectionPage extends ConsumerWidget {
  const EpisodeCollectionPage({super.key, required this.collection});

  final EpisodeCollection collection;

  List<PodcastEntry> _newEpisodes(WidgetRef ref) {
    final followed = ref.watch(
      listeningPreferencesProvider.select(
        (preferences) => preferences.podcasts,
      ),
    );
    return <PodcastEntry>[
      for (final show in podcastsForNames(followed.toSet()))
        for (final episode in show.episodes) (show: show, episode: episode),
    ]..sort((first, second) {
      final newestFirst = second.episode.date.compareTo(first.episode.date);
      return newestFirst == 0
          ? first.episode.title.compareTo(second.episode.title)
          : newestFirst;
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isSaved = collection == EpisodeCollection.saved;
    final entries = isSaved
        ? savedEpisodeEntries(ref.watch(savedEpisodesProvider)).toList()
        : _newEpisodes(ref);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go('/library/podcasts'),
        ),
        title: Text(collection.title),
        scrolledUnderElevation: 0,
      ),
      body: entries.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
              children: [
                Icon(
                  collection.icon,
                  size: 52,
                  color: SidewaveColors.highlight,
                ),
                const SizedBox(height: 16),
                Text(
                  isSaved ? 'No saved episodes yet' : 'No episodes yet',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isSaved
                      ? 'Tap Save episode on any episode to keep it here.'
                      : 'Follow a podcast to see its latest episodes here.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
                const SizedBox(height: 18),
                Center(
                  child: FilledButton(
                    onPressed: () {
                      ref
                          .read(homeFilterProvider.notifier)
                          .select(HomeFilter.podcasts);
                      context.go('/home');
                    },
                    child: const Text('Find podcasts'),
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final (:show, :episode) = entries[index];
                final startsGroup =
                    !isSaved &&
                    (index == 0 ||
                        entries[index - 1].episode.date != episode.date);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (startsGroup)
                      Padding(
                        padding: EdgeInsets.only(
                          top: index == 0 ? 0 : 14,
                          bottom: 8,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            formatPodcastDate(context, episode.date),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: SidewaveColors.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PodcastEntryTile(
                        entry: entries[index],
                        showDate: isSaved,
                        onTap: () => context.push(
                          '${collection.showPath(show.id)}/${episode.id}',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
