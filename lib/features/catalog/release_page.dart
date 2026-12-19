import '../home/radio.dart';
import '../home/radio_pages.dart';
import 'music_catalog.dart';
import 'apple_link.dart';
import '../search/search_engine.dart' show albumsIn;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/content_share_sheet.dart';
import '../../core/widgets/record_art.dart';
import '../library/playlists.dart';
import '../library/organizer.dart';
import '../player/preview_player.dart';
import '../player/queue_actions.dart';
import 'catalog.dart';

class ReleasePage extends ConsumerWidget {
  const ReleasePage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicProvider);
    final media = music.media[id];
    final release = music.tracks
        .where((release) => release.id == id)
        .firstOrNull;
    final origin = GoRouterState.of(context).uri.pathSegments.first;
    void goBack() => context.canPop() ? context.pop() : context.go('/$origin');

    if (release == null) {
      return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: goBack)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('This release is unavailable.'),
              TextButton(onPressed: goBack, child: const Text('Go back')),
            ],
          ),
        ),
      );
    }

    final artist = music.artists
        .where((artist) => artist.name == release.artist)
        .firstOrNull;
    final saved = ref.watch(
      savedReleasesProvider.select((ids) => ids.contains(id)),
    );
    final active = ref.watch(previewPlayerProvider);
    final preview = active?.release.id == id ? active?.status : null;
    final playing = preview == PreviewStatus.playing;
    final loading = preview == PreviewStatus.loading;
    final theme = Theme.of(context);
    final tint = Color.lerp(SidewaveColors.panel, release.color, .27)!;
    final action = switch (preview) {
      PreviewStatus.loading => 'Loading preview',
      PreviewStatus.playing => 'Pause sample',
      PreviewStatus.unavailable => 'Retry preview',
      _ => 'Play sample',
    };

    final tracklist = media == null || media.kind == 'Single'
        ? [release]
        : albumsIn(music)
              .firstWhere((album) => album.id == media.albumId)
              .tracks;
    void playTrack(Release track) {
      final player = ref.read(previewPlayerProvider.notifier);
      if (media == null ||
          tracklist.length == 1 ||
          active?.release.id == track.id) {
        player.toggle(track);
      } else {
        player.playFrom(
          track,
          tracklist,
          source: 'mix:album-${media.albumId}',
          title: media.album,
        );
      }
    }

    void toggle() => playTrack(release);

    Future<void> addToPlaylist() async {
      final playlist = await showModalBottomSheet<Playlist>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => _PlaylistPicker(
          release: release,
          openLibrary: () {
            Navigator.of(sheetContext).pop();
            context.go('/library');
          },
        ),
      );
      if (playlist == null || !context.mounted) return;
      ref.read(playlistsProvider.notifier).addReleases(playlist.id, [
        release.id,
      ]);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Added to ${playlist.name}')));
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: goBack),
        actions: [
          IconButton(
            tooltip: 'Song radio',
            icon: const Icon(Icons.radio_rounded),
            onPressed: () =>
                context.push(stationPath(StationKind.song, release.id)),
          ),
          IconButton(
            tooltip: 'Queue options',
            onPressed: () => queueOptions(context, ref, release),
            icon: const Icon(Icons.queue_music_rounded),
          ),
          IconButton(
            tooltip: 'Share release',
            onPressed: () => showContentShareSheet(
              context,
              heading: 'Share release',
              title: release.title,
              subtitle: release.artist,
              accent: release.color,
              artwork: RecordArt(
                track: release.id,
                color: release.color,
                radius: 14,
                rotation: -.2,
              ),
              details:
                  '${release.title} — ${release.artist}\n${media?.kind ?? "Single"} · ${release.genre}',
              linkRoute: '/release/${release.id}',
            ),
            icon: const Icon(Icons.ios_share_rounded, size: 22),
          ),
        ],
        toolbarHeight: 48,
        scrolledUnderElevation: 0,
        backgroundColor: tint,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint, SidewaveColors.canvas],
            stops: const [0, .68],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            LayoutBuilder(
              builder: (context, constraints) => Center(
                child: SizedBox.square(
                  dimension: (constraints.maxWidth * .67)
                      .clamp(0, 224)
                      .toDouble(),
                  child: RecordArt(
                    track: release.id,
                    color: release.color,
                    radius: 16,
                    rotation: -.22,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                release.title,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                  height: 1.08,
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (artist == null)
              Text(release.artist, style: theme.textTheme.titleSmall)
            else
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.push('/$origin/artist/${artist.id}'),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right_rounded, size: 17),
                  label: Text(release.artist),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.only(right: 6),
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              media == null
                  ? 'Single · ${release.genre}'
                  : '${media.kind} · ${release.genre} · ${media.duration.inSeconds}s preview',
              style: const TextStyle(color: SidewaveColors.muted),
            ),
            if (music.previews[id] case final item?) AppleLink(item.link),
            if (media != null && media.kind != 'Single')
              TextButton.icon(
                onPressed: () => context.push('/search/album/${media.albumId}'),
                icon: const Icon(Icons.album_outlined),
                label: Text('${media.album} · Track ${media.trackNumber}'),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            ref.read(savedReleasesProvider.notifier).toggle(id),
                        icon: Icon(
                          saved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                        ),
                        label: Text(
                          saved ? 'Remove from library' : 'Save to library',
                        ),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Add to playlist',
                        onPressed: addToPlaylist,
                        icon: const Icon(Icons.playlist_add_rounded),
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: action,
                  onPressed: loading ? null : toggle,
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 28,
                  ),
                  style: IconButton.styleFrom(fixedSize: const Size.square(52)),
                ),
              ],
            ),
            if (preview == PreviewStatus.unavailable)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Couldn’t play this sample. Try again.',
                  style: TextStyle(color: SidewaveColors.muted),
                ),
              ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: SidewaveColors.line),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                'Tracklist',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final t in tracklist)
              Builder(
                builder: (context) {
                  final status = active?.release.id == t.id
                      ? active?.status
                      : null;
                  final isPlaying = status == PreviewStatus.playing;
                  final waiting = status == PreviewStatus.loading;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 56,
                    onTap: waiting ? null : () => playTrack(t),
                    leading: tracklist.length > 1
                        ? Text('${music.media[t.id]!.trackNumber}')
                        : null,
                    title: Text(
                      t.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isPlaying
                            ? SidewaveColors.highlight
                            : SidewaveColors.text,
                      ),
                    ),
                    subtitle: Text(
                      waiting ? 'Loading preview…' : 'Audio sample',
                    ),
                    trailing: isPlaying
                        ? const Icon(
                            Icons.equalizer_rounded,
                            color: SidewaveColors.highlight,
                          )
                        : const Icon(
                            Icons.play_arrow_rounded,
                            color: SidewaveColors.muted,
                          ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistPicker extends ConsumerWidget {
  const _PlaylistPicker({required this.release, required this.openLibrary});

  final Release release;
  final VoidCallback openLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final org = ref.watch(organizerProvider);
    final playlists = ref
        .watch(playlistsProvider)
        .where((p) => org[p.id].rule == null)
        .toList();
    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(
            'Add to playlist',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (playlists.isEmpty) ...[
            const Text(
              'Create a playlist in Library to add this sample.',
              style: TextStyle(color: SidewaveColors.muted),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: openLibrary,
                child: const Text('Open Library'),
              ),
            ),
          ],
          for (final playlist in playlists)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.queue_music_rounded),
              title: Text(playlist.name),
              subtitle: playlist.releaseIds.contains(release.id)
                  ? const Text('Already added')
                  : null,
              trailing: playlist.releaseIds.contains(release.id)
                  ? const Icon(Icons.check_rounded)
                  : null,
              enabled: !playlist.releaseIds.contains(release.id),
              onTap: () => Navigator.of(context).pop(playlist),
            ),
        ],
      ),
    );
  }
}
