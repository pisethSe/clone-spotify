import 'package:diacritic/diacritic.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/music_catalog.dart';
import '../catalog/artist_mark.dart';
import '../home/home_page.dart';
import '../onboarding/listening_preferences.dart';
import '../podcasts/episode_collection_page.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';

enum FollowedCollection {
  artists(
    'Artists',
    'artist',
    Icons.people_outline_rounded,
    'Follow an artist to find them here.',
  ),
  podcasts(
    'Podcasts',
    'podcast',
    Icons.podcasts_rounded,
    'Follow a podcast to find it here.',
  );

  const FollowedCollection(
    this.title,
    this.itemName,
    this.icon,
    this.emptyHint,
  );

  final String title;
  final String itemName;
  final IconData icon;
  final String emptyHint;
}

typedef _CollectionEntry = ({
  String name,
  String subtitle,
  String path,
  Widget artwork,
});

enum _CollectionSort {
  recentlyAdded('Recently added'),
  alphabetical('Alphabetical');

  const _CollectionSort(this.label);
  final String label;
}

class FollowedCollectionPage extends ConsumerStatefulWidget {
  const FollowedCollectionPage({super.key, required this.collection});

  final FollowedCollection collection;

  @override
  ConsumerState<FollowedCollectionPage> createState() =>
      _FollowedCollectionPageState();
}

class _FollowedCollectionPageState
    extends ConsumerState<FollowedCollectionPage> {
  final _search = TextEditingController();
  var _sort = _CollectionSort.recentlyAdded;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _normalize(String text) => removeDiacritics(text.trim().toLowerCase());

  Future<void> _chooseSort() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selection = await showModalBottomSheet<_CollectionSort>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text('Sort by', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final option in _CollectionSort.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(option.label),
                selected: _sort == option,
                trailing: _sort == option
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
          ],
        ),
      ),
    );
    if (mounted && selection != null) setState(() => _sort = selection);
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.collection;
    final names = ref.watch(
      listeningPreferencesProvider.select(
        (preferences) => switch (collection) {
          FollowedCollection.artists => preferences.artists,
          FollowedCollection.podcasts => preferences.podcasts,
        },
      ),
    );
    final followed = switch (collection) {
      FollowedCollection.artists =>
        artistsForNames(
          names,
          ref.watch(musicProvider).artists,
        ).map<_CollectionEntry>(
          (artist) => (
            name: artist.name,
            subtitle: artist.genre,
            path: '/library/artist/${artist.id}',
            artwork: ArtistMark(artist: artist, size: 50),
          ),
        ),
      FollowedCollection.podcasts =>
        podcastsForNames(names).map<_CollectionEntry>(
          (show) => (
            name: show.name,
            subtitle: show.category,
            path: '/library/podcast/${show.id}',
            artwork: SizedBox.square(
              dimension: 50,
              child: PodcastCover(show: show),
            ),
          ),
        ),
    }.toList();
    final query = _normalize(_search.text);
    final visible = followed.reversed
        .where((artist) => _normalize(artist.name).contains(query))
        .toList();
    if (_sort == _CollectionSort.alphabetical) {
      visible.sort(
        (first, second) =>
            _normalize(first.name).compareTo(_normalize(second.name)),
      );
    }

    String itemCount(int count) =>
        '$count ${collection.itemName}${count == 1 ? '' : 's'}';

    void findMore() {
      if (collection == FollowedCollection.podcasts) {
        ref.read(homeFilterProvider.notifier).select(HomeFilter.podcasts);
        context.go('/home');
      } else {
        context.go('/search');
      }
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/library'),
        ),
        title: Text(collection.title),
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (collection == FollowedCollection.podcasts)
            for (final episodes in EpisodeCollection.values) ...[
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: SidewaveColors.panel,
                leading: Icon(episodes.icon, color: SidewaveColors.highlight),
                title: Text(
                  episodes.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  episodes.subtitle,
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: SidewaveColors.muted,
                ),
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  context.push(episodes.path);
                },
              ),
              const SizedBox(height: 12),
            ],
          if (followed.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 52),
              child: Column(
                children: [
                  Icon(
                    collection.icon,
                    size: 54,
                    color: SidewaveColors.highlight,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No followed ${collection.itemName}s yet',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    collection.emptyHint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: SidewaveColors.muted),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: findMore,
                    child: Text('Find ${collection.itemName}s'),
                  ),
                ],
              ),
            )
          else ...[
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search followed ${collection.itemName}s',
                prefixIcon: const Icon(Icons.search_rounded, size: 21),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear ${collection.itemName} search',
                        onPressed: () => setState(_search.clear),
                        icon: const Icon(Icons.close_rounded, size: 21),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                TextButton.icon(
                  onPressed: _chooseSort,
                  icon: const Icon(Icons.swap_vert_rounded, size: 19),
                  label: Text(_sort.label),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.only(right: 8),
                  ),
                ),
                Text(
                  query.isEmpty
                      ? itemCount(followed.length)
                      : '${visible.length} of ${itemCount(followed.length)}',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: SidewaveColors.muted),
                ),
              ],
            ),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  'No ${collection.itemName}s match your search.',
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
              ),
            for (final item in visible)
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 62,
                leading: item.artwork,
                title: Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  item.subtitle,
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: SidewaveColors.muted,
                ),
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  context.push(item.path);
                },
              ),
          ],
        ],
      ),
    );
  }
}
