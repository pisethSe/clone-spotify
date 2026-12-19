import '../spoken/pages.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/content_share_sheet.dart';
import 'podcast_catalog.dart';
import 'podcast_cover.dart';
import 'saved_episodes.dart';

class PodcastEpisodePage extends ConsumerWidget {
  const PodcastEpisodePage({
    super.key,
    required this.showId,
    required this.episodeId,
    this.episodeList,
    this.parentPath,
  });

  final String showId;
  final String episodeId;
  final ({String path, String title})? episodeList;
  final String? parentPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = podcastCatalog.where((show) => show.id == showId).firstOrNull;
    final episode = show?.episodes
        .where((episode) => episode.id == episodeId)
        .firstOrNull;
    final origin = GoRouterState.of(context).uri.pathSegments.first;
    final parent = parentPath ?? '/$origin';
    final showPath = '$parent/podcast/$showId';
    final list = episodeList;
    final relatedPath = list == null
        ? '$showPath/episode'
        : '${list.path}/show/$showId';

    void goBack() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(list?.path ?? (show == null ? parent : showPath));
      }
    }

    if (show == null || episode == null) {
      return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: goBack)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('This episode is unavailable.'),
                TextButton(
                  onPressed: goBack,
                  child: Text(
                    list != null
                        ? 'Back to ${list.title}'
                        : show != null
                        ? 'Back to show'
                        : parentPath != null
                        ? 'Back to podcast discovery'
                        : origin == 'library'
                        ? 'Back to Library'
                        : 'Back to Home',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final tint = Color.lerp(SidewaveColors.panel, show.color, .23)!;
    final date = formatPodcastDate(context, episode.date);
    final related = show.episodes.where((other) => other.id != episode.id);
    final savedKey = podcastEpisodeKey(showId, episodeId);
    final saved = ref.watch(
      savedEpisodesProvider.select((keys) => keys.contains(savedKey)),
    );
    const notesStyle = TextStyle(color: SidewaveColors.muted, height: 1.5);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: goBack),
        toolbarHeight: 48,
        scrolledUnderElevation: 0,
        backgroundColor: tint,
        actions: [
          if (related.isNotEmpty)
            IconButton(
              tooltip: 'More from this show',
              icon: const Icon(Icons.queue_music_rounded),
              onPressed: () async {
                final selected = await showModalBottomSheet<String>(
                  context: context,
                  useRootNavigator: true,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (sheet) => SafeArea(
                    top: false,
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'More from ${show.name}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final other in related)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            minVerticalPadding: 10,
                            leading: SizedBox.square(
                              dimension: 52,
                              child: PodcastCover(show: show),
                            ),
                            title: Text(
                              other.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              formatPodcastDate(sheet, other.date),
                              style: notesStyle,
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => Navigator.of(sheet).pop(other.id),
                          ),
                      ],
                    ),
                  ),
                );
                if (selected != null && context.mounted) {
                  context.pushReplacement('$relatedPath/$selected');
                }
              },
            ),
          IconButton(
            tooltip: 'Comments',
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () =>
                context.push('/comments?show=$showId&episode=$episodeId'),
          ),
          IconButton(
            tooltip: 'Share episode',
            icon: const Icon(Icons.ios_share_rounded, size: 22),
            onPressed: () => showContentShareSheet(
              context,
              heading: 'Share episode',
              title: episode.title,
              subtitle: show.name,
              caption: date,
              artwork: PodcastCover(show: show),
              accent: show.color,
              details:
                  '${episode.title} — ${show.name}\nPodcast episode · $date',
              linkRoute: '/home/podcast/$showId/episode/$episodeId',
            ),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint, SidewaveColors.canvas],
            stops: const [0, .53],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
          children: [
            Center(
              child: SizedBox.square(
                dimension: 152,
                child: PodcastCover(show: show),
              ),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                episode.title,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  letterSpacing: -.8,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton.icon(
                  onPressed: list != null
                      ? () => context.push(showPath)
                      : goBack,
                  icon: SizedBox.square(
                    dimension: 25,
                    child: PodcastCover(show: show),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.only(right: 10),
                  ),
                  label: Text(show.name),
                ),
                Semantics(
                  toggled: saved,
                  child: FilledButton.tonalIcon(
                    onPressed: () => ref
                        .read(savedEpisodesProvider.notifier)
                        .toggle(savedKey),
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 20,
                    ),
                    // Keep the row height stable when a narrow screen wraps the
                    // action and the saved label becomes shorter.
                    label: IndexedStack(
                      index: saved ? 1 : 0,
                      alignment: Alignment.center,
                      children: const [Text('Save episode'), Text('Saved')],
                    ),
                    style: saved
                        ? FilledButton.styleFrom(
                            backgroundColor: SidewaveColors.highlight,
                            foregroundColor: SidewaveColors.ink,
                          )
                        : null,
                  ),
                ),
              ],
            ),
            EpisodeAudio(episode.id),
            const SizedBox(height: 8),
            Text(
              date,
              style: theme.textTheme.labelMedium?.copyWith(
                color: SidewaveColors.muted,
              ),
            ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: SidewaveColors.line),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                'Show notes',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(episode.notes, style: notesStyle),
            const SizedBox(height: 12),
            Text(episode.detail, style: notesStyle),
            if (related.isNotEmpty) ...[
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  'More from ${show.name}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              for (final other in related) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: 56,
                  title: Text(
                    other.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    formatPodcastDate(context, other.date),
                    style: const TextStyle(color: SidewaveColors.muted),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: SidewaveColors.muted,
                  ),
                  onTap: () =>
                      context.pushReplacement('$relatedPath/${other.id}'),
                ),
                const Divider(height: 1, color: SidewaveColors.line),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
