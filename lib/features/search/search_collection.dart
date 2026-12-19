import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/feature_page.dart' show notice;
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../catalog/release_tile.dart';
import '../library/playlists.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import 'search_engine.dart';

class SearchCollection extends ConsumerWidget {
  const SearchCollection({required this.id, required this.isMood, super.key});
  final String id;
  final bool isMood;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicProvider);
    final mood = isMood
        ? Mood.values.where((m) => m.name == id).firstOrNull
        : null;
    final album = isMood
        ? null
        : albumsIn(music).where((r) => r.id == id).firstOrNull;
    final tracks =
        mood?.tracks(music.tracks) ?? album?.tracks ?? const <Release>[];
    final lead = tracks.firstOrNull;
    final title = mood?.label ?? album?.title ?? 'Unavailable';
    final token = id.length <= 100
        ? id
        : sha256.convert(utf8.encode(id)).toString();
    final source = 'mix:${isMood ? "mood" : "album"}-$token';
    final selected = ref.watch(
      previewQueueOrderProvider.select((q) => q.source == source),
    );
    final current = ref.watch(previewPlayerProvider);
    final playing = selected && current?.status == PreviewStatus.playing;
    final tint = Color.lerp(
      SidewaveColors.canvas,
      lead?.color ?? SidewaveColors.canvas,
      .32,
    )!;
    void back() => context.canPop() ? context.pop() : context.go('/search');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: tint,
        leading: BackButton(onPressed: back),
        title: Text(isMood ? 'Mood mix' : album?.kind ?? 'Album'),
      ),
      body: lead == null
          ? const Center(child: Text('No tracks available.'))
          : DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [tint, SidewaveColors.canvas],
                  stops: const [0, .6],
                ),
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
                children: [
                  Center(
                    child: SizedBox.square(
                      dimension: 190,
                      child: RecordArt(
                        track: lead.id,
                        color: lead.color,
                        radius: 5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 21),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.95,
                        height: 1.12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    album != null
                        ? lead.artist
                        : tracks.map((t) => t.artist).toSet().join(', '),
                    style: const TextStyle(
                      color: SidewaveColors.muted,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${tracks.length} ${tracks.length == 1 ? "track" : "tracks"}',
                          style: const TextStyle(color: SidewaveColors.muted),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Save as playlist',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          final playlists = ref.read(
                            playlistsProvider.notifier,
                          );
                          final copy = playlists.create(
                            title.characters
                                .take(maxPlaylistNameLength)
                                .toString(),
                          );
                          if (copy == null) {
                            notice(context, 'Unable to save another playlist.');
                            return;
                          }
                          playlists.addReleases(copy, tracks.map((r) => r.id));
                          context.push('/library/playlist/$copy');
                        },
                      ),
                      const SizedBox(width: 10),
                      IconButton.filled(
                        tooltip: playing ? 'Pause $title' : 'Play $title',
                        style: IconButton.styleFrom(
                          backgroundColor: SidewaveColors.green,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () => ref
                            .read(previewPlayerProvider.notifier)
                            .playFrom(
                              selected && current != null
                                  ? current.release
                                  : lead,
                              tracks,
                              source: source,
                              title: title,
                            ),
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final r in tracks)
                    ReleaseTile(
                      release: r,
                      onOpen: () => context.push('/search/release/${r.id}'),
                    ),
                ],
              ),
            ),
    );
  }
}
