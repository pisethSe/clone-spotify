import '../spoken/pages.dart';
import '../catalog/music_catalog.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/sidewave_theme.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/catalog.dart';
import '../catalog/release_tile.dart';
import '../onboarding/listening_preferences.dart';
import '../podcasts/podcast_catalog.dart';
import 'followed_collection_page.dart';
import 'playlist_page.dart';
import 'playlists.dart';
import 'organizer.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = MediaQuery.sizeOf(context).height < 700;
    final saved = ref.watch(savedReleasesProvider);
    final org = ref.watch(organizerProvider);
    final playlists = ref.watch(libraryPlaylistsProvider);
    final preferences = ref.watch(listeningPreferencesProvider);
    final collectionCounts = {
      FollowedCollection.artists: artistsForNames(
        preferences.artists,
        ref.watch(musicProvider).artists,
      ).length,
      FollowedCollection.podcasts: podcastsForNames(preferences.podcasts)
          .length,
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          if (compact)
            IconButton(
              tooltip: 'Shared playlists',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: () => context.push('/library/shared'),
            ),
          IconButton(
            tooltip: 'Downloads',
            icon: const Icon(Icons.download_outlined),
            onPressed: () => context.push('/downloads'),
          ),
          IconButton(
            tooltip: 'Recently played',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.push('/library/history'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        children: [
          if (!compact)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xffd9bdfe), Color(0xfff0afcb)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.group_add_outlined,
                  color: SidewaveColors.ink,
                ),
              ),
              title: const Text(
                'Shared playlists',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text('Create or join a playlist'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/library/shared'),
            ),
          if (!compact) const SpokenLink(),
          for (final entry in collectionCounts.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: SidewaveColors.panel,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(entry.key.icon, color: SidewaveColors.highlight),
              ),
              title: Text(
                entry.key.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${entry.value} followed',
                style: const TextStyle(color: SidewaveColors.muted),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/library/${entry.key.name}'),
            ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Playlists',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Organize playlists',
                    icon: const Icon(Icons.folder_copy_outlined),
                    onPressed: () => context.push('/library/organize'),
                  ),
                ],
              ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.add_rounded),
                label: const Text('New playlist'),
                onPressed: playlists.length >= maxPlaylists
                    ? null
                    : () async {
                        final name = await promptPlaylistName(context);
                        if (name == null || !context.mounted) return;
                        final id = ref
                            .read(playlistsProvider.notifier)
                            .create(name);
                        if (id != null) context.push('/library/playlist/$id');
                      },
              ),
            ],
          ),
          if (playlists.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Create a playlist for your favorite samples.',
                style: TextStyle(color: SidewaveColors.muted),
              ),
            ),
          for (final playlist in playlists)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SizedBox.square(
                dimension: 48,
                child: PlaylistCover(
                  playlistId: playlist.id,
                  releases: playlistReleases(
                    playlist,
                    ref.watch(musicProvider).tracks,
                  ),
                ),
              ),
              title: Text(
                playlist.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                [
                  if (org[playlist.id].pinned) 'Pinned',
                  if (org[playlist.id].rule != null) 'Smart',
                  ?org.folders[org[playlist.id].folder],
                  playlistSampleCount(playlist.releaseIds.length),
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/library/playlist/${playlist.id}'),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Saved releases',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: () => context.push('/library/saved'),
                child: const Text('See all'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (saved.isEmpty) ...[
            const Icon(
              Icons.bookmarks_outlined,
              size: 42,
              color: SidewaveColors.highlight,
            ),
            const SizedBox(height: 14),
            Text(
              'Your saved releases go here',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 7),
            const Text(
              'Save a release while browsing and find it here later.',
              textAlign: TextAlign.center,
              style: TextStyle(color: SidewaveColors.muted),
            ),
            const SizedBox(height: 18),
            Center(
              child: FilledButton(
                onPressed: () => context.go('/search'),
                child: const Text('Browse releases'),
              ),
            ),
          ] else
            for (final release
                in ref
                    .watch(musicProvider)
                    .tracks
                    .where((release) => saved.contains(release.id)))
              ReleaseTile(
                release: release,
                onOpen: () => context.push('/library/release/${release.id}'),
              ),
          if (compact) const SpokenLink(),
        ],
      ),
    );
  }
}
