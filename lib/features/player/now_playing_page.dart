import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../catalog/apple_link.dart';
import '../catalog/music_catalog.dart';
import 'playback_speed_page.dart';
import 'preview_player.dart';
import 'player_motion.dart';
import 'player_preferences.dart';
import 'preview_queue_order.dart';
import 'preview_queue_page.dart';
import 'queue_actions.dart';
import 'sleep_timer_page.dart';
import 'sleep_timer.dart';
import '../../core/widgets/content_share_sheet.dart';

class NowPlayingPage extends ConsumerWidget {
  const NowPlayingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(previewPlayerProvider);
    final release = preview?.release;
    final speed = ref.watch(previewSpeedProvider);

    void closePlayer() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    }

    return PlayerPull(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close player',
            onPressed: closePlayer,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
          title: Text(
            'Now playing',
            style: TextStyle(
              fontSize: MediaQuery.sizeOf(context).width < 355 ? 16 : 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          titleSpacing: 0,
          centerTitle: true,
          actions: [
            if (release != null)
              Tooltip(
                message: 'Playback speed',
                excludeFromSemantics: true,
                child: TextButton(
                  onPressed: () => context.push(PlaybackSpeedPage.path),
                  child: Text(
                    playbackSpeedLabel(speed),
                    semanticsLabel:
                        'Playback speed, ${playbackSpeedLabel(speed)}',
                  ),
                ),
              ),
            if (release != null)
              IconButton(
                tooltip: 'Preview queue',
                icon: const Icon(Icons.queue_music_rounded),
                onPressed: () {
                  playerFeedback(ref);
                  context.push(PreviewQueuePage.path, extra: 'overPlayer');
                },
              ),
          ],
        ),
        body: preview == null || release == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.headphones_rounded,
                        size: 42,
                        color: SidewaveColors.highlight,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Nothing playing',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text('Play a sample from Home to get started.'),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: closePlayer,
                        child: const Text('Browse Home'),
                      ),
                    ],
                  ),
                ),
              )
            : _PlayerControls(preview: preview),
      ),
    );
  }
}

class _PlayerControls extends ConsumerWidget {
  const _PlayerControls({required this.preview});

  final AudioPreview preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final release = preview.release;
    final player = ref.read(previewPlayerProvider.notifier);
    final playing = preview.status == PreviewStatus.playing;
    final loading = preview.status == PreviewStatus.loading;
    final unavailable = preview.status == PreviewStatus.unavailable;
    final queue = ref.watch(previewQueueOrderProvider);
    final timer = ref.watch(sleepTimerProvider) != null;
    final previous = queue.destination(release.id, -1);
    final next = queue.destination(release.id, 1);
    final compact = MediaQuery.sizeOf(context).width < 355;
    final usable =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).vertical;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final large = scale > 1.3;
    final short = usable < 730 || (large && usable < 850);
    final extra = (scale - 1).clamp(0.0, 2.0);
    final artworkLimit = (usable - (short ? 374 : 446) - extra * 138).clamp(
      88.0,
      365.0,
    );
    final repeat = queue.repeat;
    final repeatLabel = switch (repeat) {
      QueueRepeat.off => 'Repeat off',
      QueueRepeat.all => 'Repeat all',
      QueueRepeat.one => 'Repeat one',
    };
    final saved = ref.watch(
      savedReleasesProvider.select((ids) => ids.contains(release.id)),
    );

    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 480),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(SidewaveColors.ink, release.color, .48)!,
            SidewaveColors.canvas,
          ],
          stops: const [0, .78],
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox.expand(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : 24,
              short ? 6 : 14,
              compact ? 16 : 24,
              short ? 8 : 20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 365),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: short ? 8 : 18),
                        child: Text(
                          queue.title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: artworkLimit),
                        child: PlayerPull(
                          child: GestureDetector(
                            onHorizontalDragEnd: (event) {
                              final v = event.primaryVelocity ?? 0;
                              if (v.abs() > 140 &&
                                  (v < 0 ? next : previous) != null) {
                                playerFeedback(ref);
                                player.skip(v < 0 ? 1 : -1);
                              }
                            },
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: AnimatedScale(
                                scale: playing ? 1 : .94,
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black38,
                                        blurRadius: 22,
                                        offset: Offset(0, 7),
                                      ),
                                    ],
                                  ),
                                  child: TrackChange(
                                    track: release.id,
                                    child: SizedBox.expand(
                                      child: RecordArt(
                                        track: release.id,
                                        color: release.color,
                                        radius: 7,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: short ? 13 : 27),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  release.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontSize: large && compact ? 20 : null,
                                        height: large ? 1.12 : null,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -.8,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                large
                                    ? release.artist
                                    : '${release.artist} · Audio sample',
                                style: const TextStyle(
                                  color: SidewaveColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: saved
                              ? 'Remove from library'
                              : 'Save to library',
                          icon: PlayerAction(
                            active: saved,
                            child: Icon(
                              saved
                                  ? Icons.check_circle_rounded
                                  : Icons.add_circle_outline_rounded,
                              color: saved
                                  ? SidewaveColors.green
                                  : Colors.white,
                              size: 30,
                            ),
                          ),
                          onPressed: () {
                            playerFeedback(ref, impact: true);
                            ref
                                .read(savedReleasesProvider.notifier)
                                .toggle(release.id);
                          },
                        ),
                      ],
                    ),
                    SizedBox(height: short ? 5 : 16),
                    if (unavailable)
                      Semantics(
                        liveRegion: true,
                        child: const Text(
                          'This sample couldn’t play. Try again.',
                          style: TextStyle(color: SidewaveColors.muted),
                        ),
                      )
                    else if (loading)
                      const LinearProgressIndicator(
                        minHeight: 3,
                        semanticsLabel: 'Loading sample',
                      )
                    else
                      _SampleProgress(
                        key: ValueKey(release.id),
                        player: player,
                      ),
                    SizedBox(height: short ? 5 : 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        QueueModeButton(
                          label: queue.shuffled
                              ? 'Turn off shuffle'
                              : 'Shuffle',
                          icon: Icons.shuffle_rounded,
                          enabled: queue.shuffled,
                          onPressed: queue.length < 2
                              ? null
                              : () => player.setShuffle(!queue.shuffled),
                        ),
                        IconButton(
                          tooltip: 'Previous sample',
                          onPressed: previous != null
                              ? () {
                                  playerFeedback(ref);
                                  player.skip(-1);
                                }
                              : null,
                          icon: const Icon(
                            Icons.skip_previous_rounded,
                            size: 29,
                          ),
                        ),
                        IconButton.filled(
                          tooltip: ModalRoute.isCurrentOf(context) != true
                              ? null
                              : playing
                              ? 'Pause sample'
                              : unavailable
                              ? 'Retry sample'
                              : 'Play sample',
                          onPressed: loading
                              ? null
                              : () {
                                  playerFeedback(ref, impact: true);
                                  player.toggle(release);
                                },
                          icon: PlayerAction(
                            active: playing,
                            child: Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 37,
                            ),
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            fixedSize: Size.square(compact ? 60 : 68),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next sample',
                          onPressed: next != null
                              ? () {
                                  playerFeedback(ref);
                                  player.skip(1);
                                }
                              : null,
                          icon: const Icon(Icons.skip_next_rounded, size: 29),
                        ),
                        QueueModeButton(
                          label: repeatLabel,
                          icon: repeat == QueueRepeat.one
                              ? Icons.repeat_one_rounded
                              : Icons.repeat_rounded,
                          enabled: repeat != QueueRepeat.off,
                          onPressed: () => player.setRepeat(
                            QueueRepeat.values[(repeat.index + 1) %
                                QueueRepeat.values.length],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: short ? 5 : 16),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Listening devices',
                          onPressed: () => context.push('/devices'),
                          icon: const Icon(
                            Icons.speaker_group_outlined,
                            size: 23,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Lyrics',
                          onPressed: () => context.push('/now-playing/lyrics'),
                          icon: const Icon(Icons.lyrics_outlined),
                        ),
                        IconButton(
                          tooltip: 'Sound settings',
                          onPressed: () => context.push('/now-playing/sound'),
                          icon: const Icon(Icons.tune_rounded),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: timer ? 'Sleep timer active' : 'Sleep timer',
                          onPressed: () => context.push(SleepTimerPage.path),
                          icon: Icon(
                            timer
                                ? Icons.bedtime_rounded
                                : Icons.bedtime_outlined,
                            color: timer ? SidewaveColors.green : null,
                            size: 22,
                          ),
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
                            ),
                            details:
                                '${release.title} — ${release.artist}\nSingle · ${release.genre}',
                            linkRoute: '/release/${release.id}',
                          ),
                          icon: const Icon(Icons.ios_share_rounded, size: 22),
                        ),
                      ],
                    ),
                    if (ref.watch(musicProvider).previews[release.id]
                        case final item?)
                      AppleLink(item.link),
                    TextButton.icon(
                      onPressed: () => context.push('/listening-stats'),
                      icon: const Icon(Icons.bar_chart_rounded),
                      label: const Text('Listening stats'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SampleProgress extends StatefulWidget {
  const _SampleProgress({super.key, required this.player});

  final PreviewPlayer player;

  @override
  State<_SampleProgress> createState() => _SampleProgressState();
}

class _SampleProgressState extends State<_SampleProgress> {
  double? _selection;

  String _time(double milliseconds) {
    final seconds = milliseconds ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final duration = player.duration?.inMilliseconds.toDouble() ?? 0;
    return StreamBuilder<Duration>(
      stream: player.positions,
      initialData: player.position,
      builder: (context, snapshot) {
        final elapsed =
            _selection ?? snapshot.data?.inMilliseconds.toDouble() ?? 0;
        final position = elapsed.clamp(0.0, duration);
        return Column(
          children: [
            Slider(
              semanticFormatterCallback: (value) =>
                  '${_time(value)} of ${_time(duration)}',
              max: duration > 0 ? duration : 1,
              value: position,
              label: _time(position),

              onChanged: duration <= 0
                  ? null
                  : (value) => setState(() => _selection = value),
              onChangeEnd: (value) async {
                await player.seek(Duration(milliseconds: value.round()));
                if (mounted) setState(() => _selection = null);
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Text(_time(position)), Text(_time(duration))],
            ),
          ],
        );
      },
    );
  }
}
