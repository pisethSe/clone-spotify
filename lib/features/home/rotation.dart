part of 'home_page.dart';

final rotationProvider = Provider<List<Release>>((ref) {
  final music = ref.watch(musicProvider);
  final hidden = ref.watch(hiddenRecommendationsProvider);
  return [
    for (final track in music.tracks)
      if (music.previews.containsKey(track.id) && !hidden.contains(track.id))
        track,
  ];
});

void _playPick(WidgetRef ref, Release song) {
  ref
      .read(previewPlayerProvider.notifier)
      .playFrom(
        song,
        ref.read(rotationProvider),
        source: 'mix:rotation',
        title: 'On rotation',
      );
}

class _ShufflePicks extends ConsumerWidget {
  const _ShufflePicks();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton.filled(
      tooltip: 'Shuffle picks',
      style: IconButton.styleFrom(
        backgroundColor: SidewaveColors.green,
        foregroundColor: Colors.black,
        minimumSize: const Size.square(44),
      ),
      onPressed: () {
        final first = ref
            .read(previewQueueOrderProvider.notifier)
            .shufflePicks(
              ref.read(rotationProvider),
              current: ref.read(previewPlayerProvider)?.release,
            );
        if (first != null) {
          ref.read(previewPlayerProvider.notifier).start(first);
          context.push('/now-playing');
        }
      },
      icon: const Icon(Icons.shuffle_rounded, size: 24),
    );
  }
}

class _RotationShelf extends ConsumerWidget {
  const _RotationShelf();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(rotationProvider);
    if (songs.isEmpty) return const SizedBox.shrink();
    final artists = <String>{};
    final picks = songs.where((r) => artists.add(r.artist)).toList();
    final width = (MediaQuery.sizeOf(context).width * .36).clamp(126.0, 178.0);
    final active = ref.watch(
      previewPlayerProvider.select(
        (state) =>
            state?.status == PreviewStatus.playing ? state?.release.id : null,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => context.push('/home/rotation'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'On rotation',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.8,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 22),
                        ],
                      ),
                      Text(
                        '${songs.length} previews · Apple Music',
                        style: const TextStyle(
                          color: SidewaveColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const _ShufflePicks(),
            ],
          ),
        ),
        SizedBox(
          height: width + 23 + MediaQuery.textScalerOf(context).scale(34),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: picks.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final track = picks[i];
              final playing = active == track.id;
              return SizedBox(
                width: width,
                child: Semantics(
                  button: true,
                  label:
                      '${playing ? "Pause" : "Play"} ${track.title} by ${track.artist}',
                  child: InkWell(
                    onTap: () => _playPick(ref, track),
                    onLongPress: () =>
                        context.push('/home/release/${track.id}'),
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox.square(
                            dimension: width,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                RecordArt(
                                  track: track.id,
                                  color: track.color,
                                  radius: 6,
                                ),
                                if (playing)
                                  const Positioned(
                                    bottom: 8,
                                    right: 8,
                                    child: CircleAvatar(
                                      backgroundColor: Colors.black87,
                                      radius: 16,
                                      child: Icon(
                                        Icons.graphic_eq_rounded,
                                        size: 20,
                                        color: SidewaveColors.green,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                              color: playing
                                  ? SidewaveColors.green
                                  : Colors.white,
                              letterSpacing: -.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.25,
                              color: SidewaveColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class RotationPage extends ConsumerWidget {
  const RotationPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(rotationProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('On rotation'),
        actions: [
          if (songs.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: _ShufflePicks(),
            ),
        ],
      ),
      body: songs.isEmpty
          ? const Center(child: Text('No picks available'))
          : ListView.builder(
              itemCount: songs.length + 1,
              padding: const EdgeInsets.only(bottom: 24),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: Text(
                      '${songs.length} songs · 30-second previews provided courtesy of iTunes',
                      style: const TextStyle(
                        color: SidewaveColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  );
                }
                final song = songs[i - 1];
                return _HomeTrack(
                  song,
                  recommendation: true,
                  onPlay: () => _playPick(ref, song),
                );
              },
            ),
    );
  }
}
