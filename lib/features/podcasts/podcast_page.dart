import 'package:diacritic/diacritic.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/content_share_sheet.dart';
import '../onboarding/listening_preferences.dart';
import 'podcast_catalog.dart';
import 'podcast_cover.dart';

enum _ShowSection { episodes, about, similar }

class PodcastPage extends ConsumerStatefulWidget {
  const PodcastPage({super.key, required this.id, this.parentPath});

  final String id;
  final String? parentPath;

  @override
  ConsumerState<PodcastPage> createState() => _PodcastPageState();
}

class _PodcastPageState extends ConsumerState<PodcastPage> {
  final _search = TextEditingController();
  var _section = _ShowSection.episodes;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _normalize(String value) =>
      removeDiacritics(value.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final origin = GoRouterState.of(context).uri.pathSegments.first;
    final parentPath = widget.parentPath ?? '/$origin';
    void goBack() => context.canPop() ? context.pop() : context.go(parentPath);

    final show = podcastCatalog
        .where((show) => show.id == widget.id)
        .firstOrNull;
    if (show == null) {
      return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: goBack)),
        body: Center(
          child: TextButton(
            onPressed: goBack,
            child: const Text('Show unavailable · Go back'),
          ),
        ),
      );
    }

    final followed = ref.watch(
      listeningPreferencesProvider.select(
        (preferences) => preferences.podcasts.contains(show.name),
      ),
    );
    final tint = Color.lerp(SidewaveColors.panel, show.color, .22)!;
    final query = _normalize(_search.text);
    final episodes = show.episodes.where(
      (episode) =>
          _normalize('${episode.title} ${episode.notes}').contains(query),
    );

    void toggleFollow() => ref
        .read(listeningPreferencesProvider.notifier)
        .togglePodcast(show.name);

    return DefaultTabController(
      length: _ShowSection.values.length,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: goBack),
          toolbarHeight: 48,
          scrolledUnderElevation: 0,
          backgroundColor: tint,
          actions: [
            IconButton(
              tooltip: 'Rate this show',
              icon: const Icon(Icons.star_border),
              onPressed: () => context.push('/rating?show=${show.id}'),
            ),
            IconButton(
              tooltip: 'Share show',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                showContentShareSheet(
                  context,
                  heading: 'Share show',
                  title: show.name,
                  subtitle: show.host,
                  caption: '${show.category} · Podcast',
                  artwork: PodcastCover(show: show),
                  accent: show.color,
                  details:
                      '${show.name} — ${show.host}\n${show.category} · Podcast',
                  linkRoute: '/home/podcast/${show.id}',
                );
              },
            ),
          ],
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tint, SidewaveColors.canvas],
              stops: const [0, .46],
            ),
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox.square(
                    dimension: 96,
                    child: PodcastCover(show: show),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${show.category} · Podcast',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: SidewaveColors.muted),
                        ),
                        const SizedBox(height: 5),
                        Semantics(
                          header: true,
                          child: Text(
                            show.name,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.08,
                                  letterSpacing: -.7,
                                ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          show.host,
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: followed
                    ? OutlinedButton.icon(
                        onPressed: toggleFollow,
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Following'),
                      )
                    : FilledButton.icon(
                        onPressed: toggleFollow,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Follow show'),
                      ),
              ),
              const SizedBox(height: 12),
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                dividerColor: SidewaveColors.line,
                onTap: (index) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() => _section = _ShowSection.values[index]);
                },
                tabs: const [
                  Tab(text: 'Episodes'),
                  Tab(text: 'About'),
                  Tab(text: 'Similar shows'),
                ],
              ),
              if (_section == _ShowSection.about)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(
                    show.description,
                    style: const TextStyle(
                      color: SidewaveColors.text,
                      height: 1.5,
                    ),
                  ),
                )
              else if (_section == _ShowSection.similar) ...[
                const SizedBox(height: 10),
                for (final related in similarShows(show.id))
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 7),
                    minTileHeight: 76,
                    leading: SizedBox.square(
                      dimension: 50,
                      child: PodcastCover(show: related),
                    ),
                    title: Text(
                      related.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${related.category} · ${related.host}',
                          style: const TextStyle(
                            color: SidewaveColors.highlight,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          related.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                      ],
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: SidewaveColors.muted,
                    ),
                    onTap: () =>
                        context.push('$parentPath/podcast/${related.id}'),
                  ),
              ] else ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Find an episode',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear episode search',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                if (episodes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'No episodes match your search.',
                      style: TextStyle(color: SidewaveColors.muted),
                    ),
                  ),
                for (final episode in episodes)
                  _EpisodeNotes(
                    key: ValueKey(episode.id),
                    episode: episode,
                    onOpen: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      context.push(
                        '$parentPath/podcast/${show.id}/episode/${episode.id}',
                      );
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeNotes extends StatefulWidget {
  const _EpisodeNotes({super.key, required this.episode, required this.onOpen});

  final PodcastEpisode episode;
  final VoidCallback onOpen;

  @override
  State<_EpisodeNotes> createState() => _EpisodeNotesState();
}

class _EpisodeNotesState extends State<_EpisodeNotes> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onOpen,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          episode.title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatPodcastDate(context, episode.date),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: SidewaveColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Semantics(
                expanded: _expanded,
                child: IconButton(
                  tooltip:
                      '${_expanded ? 'Collapse' : 'Expand'} notes for ${episode.title}',
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: SidewaveColors.muted,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14, right: 38),
            child: Text(
              episode.notes,
              maxLines: _expanded ? null : 2,
              overflow: _expanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
              style: const TextStyle(color: SidewaveColors.muted, height: 1.42),
            ),
          ),
          const Divider(height: 1, color: SidewaveColors.line),
        ],
      ),
    );
  }
}
