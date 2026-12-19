import '../catalog/music_catalog.dart';

import '../home/discovery.dart';
import '../library/playlists.dart';
import '../library/playlist_page.dart';
import 'search_activity.dart';
import 'search_engine.dart';
import 'search_widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/artist_mark.dart';
import '../catalog/catalog.dart';
import '../catalog/release_tile.dart';
import '../podcasts/podcast_entry_tile.dart';
import '../podcasts/podcast_cover.dart';
import 'artist_directory_page.dart';
import 'music_genres.dart';
import 'podcast_directory_page.dart';
import 'recent_searches.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final _search = TextEditingController(text: widget.initialQuery);
  String _scope = 'All';

  void _apply(String term) {
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(recentSearchesProvider.notifier).remember(term);
    setState(() {
      _scope = 'All';
      _search.value = TextEditingValue(
        text: term,
        selection: TextSelection.collapsed(offset: term.length),
      );
    });
  }

  void _open(String path, {String? track}) {
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(recentSearchesProvider.notifier).remember(_search.text);
    if (track != null && _search.text.trim().isNotEmpty) {
      ref.read(searchActivityProvider.notifier).selected(track);
    }
    context.push(path);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = normalizeQuery(_search.text);
    final music = ref.watch(musicProvider);
    final remote = music.online && query.isNotEmpty && query.length <= 120
        ? ref.watch(searchMusicProvider(query)).asData?.value
        : null;
    final catalog = music.tracks;
    final search = searchCatalog(
      text: query,
      music: music,
      library: ref.watch(libraryPlaylistsProvider),
      preferred: ref.watch(discoveryProvider).home,
      recent: ref.watch(recentSearchesProvider),
      visibleIds: remote,
    );
    final results = search.tracks;
    final artistResults = search.artists;
    final showResults = search.shows;
    final episodes = search.episodes;
    final counts = search.counts;
    final total = search.total;
    final active = (counts[_scope] ?? 0) > 0 ? _scope : 'All';
    final albums = active == 'Albums' ? search.albums : search.distinctAlbums;
    bool include(String scope) => active == 'All' || active == scope;
    final compact =
        MediaQuery.textScalerOf(context).scale(16) > 20 ||
        MediaQuery.sizeOf(context).width < 360;
    void events() {
      FocusManager.instance.primaryFocus?.unfocus();
      context.push('/search/events');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
        actions: [
          if (compact)
            IconButton(
              tooltip: 'Live events',
              icon: const Icon(Icons.calendar_month_outlined),
              onPressed: events,
            )
          else
            TextButton.icon(
              icon: const Icon(Icons.calendar_month_outlined, size: 20),
              label: const Text('Live events'),
              onPressed: events,
            ),
          IconButton(
            tooltip: 'Ask Sidewave',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => context.push('/ask'),
          ),
          IconButton(
            tooltip: 'Recent searches',
            icon: const Icon(Icons.history_rounded),
            onPressed: () async {
              FocusManager.instance.primaryFocus?.unfocus();
              final term = await context.push<String>(RecentSearchesPage.path);
              if (term != null && mounted) {
                _apply(term);
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _search,
              maxLength: 120,
              autocorrect: false,
              onChanged: (_) => setState(() => _scope = 'All'),
              onSubmitted: ref.read(recentSearchesProvider.notifier).remember,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Artists, songs, playlists',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => setState(() {
                          _search.clear();
                          _scope = 'All';
                        }),
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          if (query.isNotEmpty && total > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in {'All': total, ...counts}.entries)
                      if (entry.value > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            showCheckmark: false,
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 3,
                            ),
                            label: Text('${entry.key} (${entry.value})'),
                            selected: active == entry.key,
                            selectedColor: SidewaveColors.green,
                            backgroundColor: SidewaveColors.panel,
                            labelStyle: TextStyle(
                              color: active == entry.key
                                  ? Colors.black
                                  : Colors.white,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) =>
                                setState(() => _scope = entry.key),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                if (query.isEmpty) {
                  try {
                    ref.invalidate(trendingTracksProvider);
                    await ref.read(trendingTracksProvider.future);
                  } catch (_) {
                    /* Local ideas remain available. */
                  }
                } else if (music.online) {
                  ref.invalidate(searchMusicProvider(query));
                }
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                key: ValueKey((query, active)),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  if (query.isNotEmpty &&
                      active == 'All' &&
                      search.suggestions.isNotEmpty) ...[
                    QueryChips(terms: search.suggestions, onPick: _apply),
                    const SizedBox(height: 10),
                  ],
                  if (query.isEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SearchIdeas(onPick: _apply),
                        for (final link in [
                          (
                            title: 'Browse artists',
                            icon: Icons.groups_outlined,
                            path: ArtistDirectoryPage.path,
                          ),
                          (
                            title: 'Browse podcasts',
                            icon: Icons.podcasts_rounded,
                            path: PodcastDirectoryPage.path,
                          ),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              borderRadius: BorderRadius.circular(10),
                              clipBehavior: Clip.antiAlias,
                              color: SidewaveColors.panel,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                leading: Icon(
                                  link.icon,
                                  color: SidewaveColors.highlight,
                                ),
                                title: Text(
                                  link.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  context.push(link.path);
                                },
                              ),
                            ),
                          ),
                        const SizedBox(height: 18),
                        Semantics(
                          header: true,
                          child: Text(
                            'Browse genres',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final useTwoColumns =
                                constraints.maxWidth >= 260 &&
                                MediaQuery.textScalerOf(context).scale(16) < 26;
                            final width = useTwoColumns
                                ? (constraints.maxWidth - 10) / 2
                                : constraints.maxWidth;
                            return Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                for (final entry in groupByGenre(
                                  catalog,
                                ).entries)
                                  SizedBox(
                                    width: width,
                                    child: _GenreCard(
                                      release: entry.value.first,
                                      onTap: () {
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        context.push(
                                          '/search/genre/${entry.key}',
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  if (include('Artists') && artistResults.isNotEmpty) ...[
                    Text(
                      'Artists',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final artist in artistResults)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ArtistMark(artist: artist, size: 48),
                        title: Text(
                          artist.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Artist',
                          style: TextStyle(color: SidewaveColors.muted),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: SidewaveColors.muted,
                        ),
                        onTap: () => _open('/search/artist/${artist.id}'),
                      ),
                    if (results.isNotEmpty) const SizedBox(height: 12),
                  ],
                  if (total == 0)
                    const Text(
                      'No matches. Try a different search.',
                      style: TextStyle(color: SidewaveColors.muted),
                    )
                  else if (query.isNotEmpty &&
                      active == 'All' &&
                      artistResults.isEmpty &&
                      results.length == 1)
                    TopTrack(
                      results.first,
                      onOpen: () => _open(
                        '/search/release/${results.first.id}',
                        track: results.first.id,
                      ),
                      onPlay: () {
                        ref
                            .read(recentSearchesProvider.notifier)
                            .remember(_search.text);
                        ref
                            .read(searchActivityProvider.notifier)
                            .selected(results.first.id);
                      },
                    )
                  else if (include('Tracks') && results.isNotEmpty) ...[
                    Text(
                      query.isEmpty ? 'Browse releases' : 'Tracks',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final release in results)
                      ReleaseTile(
                        release: release,
                        onOpen: () => _open(
                          '/search/release/${release.id}',
                          track: release.id,
                        ),
                      ),
                  ],
                  if (include('Albums') && albums.isNotEmpty) ...[
                    Text(
                      'Albums',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final album in albums)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox.square(
                          dimension: 48,
                          child: RecordArt(
                            track: album.tracks.first.id,
                            color: album.tracks.first.color,
                            radius: 4,
                          ),
                        ),
                        title: Text(
                          album.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${album.kind} · ${album.tracks.first.artist}',
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open(
                          '/search/album/${album.id}',
                          track: album.kind == 'Single'
                              ? album.tracks.first.id
                              : null,
                        ),
                      ),
                  ],
                  if (include('Playlists') && search.playlists.isNotEmpty) ...[
                    Text(
                      'Playlists',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final p in search.playlists)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox.square(
                          dimension: 48,
                          child: PlaylistCover(
                            playlistId: p.id,
                            releases: playlistReleases(p, catalog),
                          ),
                        ),
                        title: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Playlist · ${playlistSampleCount(playlistReleases(p, catalog).length)}',
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open('/library/playlist/${p.id}'),
                      ),
                  ],
                  if (include('Podcasts') && showResults.isNotEmpty) ...[
                    Text(
                      'Podcasts',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final show in showResults)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SizedBox.square(
                          dimension: 48,
                          child: PodcastCover(show: show),
                        ),
                        title: Text(
                          show.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${show.category} · ${show.host}',
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _open('/search/podcast/${show.id}'),
                      ),
                    const SizedBox(height: 12),
                  ],
                  if (include('Episodes') && episodes.isNotEmpty) ...[
                    Text(
                      'Episodes',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    for (final entry in episodes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PodcastEntryTile(
                          entry: entry,
                          showDate: true,
                          onTap: () => _open(
                            '/search/show/${entry.show.id}/${entry.episode.id}',
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GenreCard extends StatelessWidget {
  const _GenreCard({required this.release, required this.onTap});

  final Release release;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(SidewaveColors.ink, release.color, .29),
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 84),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  release.genre,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox.square(
                dimension: 42,
                child: Transform.rotate(
                  angle: .18,
                  child: RecordArt(
                    track: release.id,
                    color: release.color,
                    radius: 7,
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
