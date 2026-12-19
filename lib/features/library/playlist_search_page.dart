import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/filter_field.dart';
import '../catalog/catalog.dart';
import '../catalog/release_tile.dart';
import 'playlist_page.dart';
import 'playlists.dart';

class PlaylistSearchPage extends ConsumerStatefulWidget {
  const PlaylistSearchPage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<PlaylistSearchPage> createState() => _PlaylistSearchPageState();
}

class _PlaylistSearchPageState extends ConsumerState<PlaylistSearchPage> {
  String query = '';
  String? genre;
  @override
  Widget build(BuildContext context) {
    final playlist = ref
        .watch(libraryPlaylistsProvider)
        .where((item) => item.id == widget.id)
        .firstOrNull;
    final tracks = playlist == null
        ? const <Release>[]
        : playlistReleases(playlist, ref.watch(musicProvider).tracks);
    final genres = tracks.map((track) => track.genre).toSet();
    final selected = genres.contains(genre) ? genre : null;
    final matches = tracks
        .where(
          (track) =>
              (selected == null || track.genre == selected) &&
              searchKey('${track.title} ${track.artist} ${track.genre}')
                  .contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Find in playlist')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (playlist == null)
            const Text('This playlist is unavailable.')
          else ...[
            Row(
              children: [
                SizedBox.square(
                  dimension: 52,
                  child: PlaylistCover(playlistId: widget.id, releases: tracks),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        playlist.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        playlistSampleCount(tracks.length),
                        style: const TextStyle(color: SidewaveColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (tracks.isEmpty)
              const Text('Add releases to start listening.')
            else ...[
              FilterField(
                hint: 'Title, artist, or genre',
                onChanged: (value) => setState(() => query = value),
              ),
              const SizedBox(height: 10),
              if (genres.length > 1)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final option in [null, ...genres])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(option ?? 'All'),
                            showCheckmark: false,
                            selected: selected == option,
                            onSelected: (_) => setState(() => genre = option),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (matches.isEmpty) ...[
                const SizedBox(height: 24),
                const Text(
                  'No matches in this playlist.',
                  style: TextStyle(color: SidewaveColors.muted),
                  textAlign: TextAlign.center,
                ),
                if (selected != null)
                  TextButton(
                    onPressed: () => setState(() => genre = null),
                    child: const Text('Show all genres'),
                  ),
              ] else
                for (final track in matches)
                  ReleaseTile(
                    release: track,
                    onOpen: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      context.push(
                        '/library/playlist/${widget.id}/find/release/${track.id}',
                      );
                    },
                  ),
            ],
          ],
        ],
      ),
    );
  }
}
