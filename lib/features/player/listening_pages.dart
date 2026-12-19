import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/music_catalog.dart';
import 'listening_history.dart';
import 'preview_player.dart';
import 'sound.dart';

const demoLines = <String, List<String>>{
  "violet-skies": [
    "Streetlights bloom",
    "In the rearview glass",
    "Violet skies",
    "And the miles roll past",
  ],
  "the-long-way": [
    "Leave the map",
    "By the garden gate",
    "Take the long way",
    "We can stay out late",
  ],
  "glass-hours": [
    "Hands on the dial",
    "Glass hours glow",
    "Hold still a while",
    "Then let it go",
  ],
  "soft-tides": [
    "Slow like the water",
    "Warm on the sand",
    "Soft tides returning",
    "To the palm of my hand",
  ],
  "night-service": [
    "Last train humming",
    "Silver on the tracks",
    "Keep the night running",
    "Till the daylight comes back",
  ],
  "open-window": [
    "Open the window",
    "Let the rain in",
    "Breathe for a moment",
    "Start over again",
  ],
  "after-the-bridge": [
    "Out past the bridge",
    "We turn to the sun",
    "Over the ridge",
    "Two shadows run",
  ],
  "blue-hour": [
    "The boats drift home",
    "The city turns blue",
    "One quiet hour",
    "Just the harbor and you",
  ],
};
int lineIndex(int elapsed, int duration, int count) =>
    duration <= 0 || count <= 0
    ? -1
    : ((elapsed * count) ~/ duration).clamp(0, count - 1);

class LyricsPage extends ConsumerWidget {
  const LyricsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(previewPlayerProvider);
    final release = preview?.release;
    final lines = demoLines[release?.id];
    if (release == null || lines == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lyrics')),
        body: Center(child: caption('No timed lines available.')),
      );
    }
    final player = ref.read(previewPlayerProvider.notifier);
    final playing = preview!.status == PreviewStatus.playing;
    final length = player.duration?.inMilliseconds ?? 0;
    final tint = Color.lerp(ink, release.color, .70)!;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 175);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lyrics'),
        actions: [
          action(
            playing ? 'Pause sample' : 'Play sample',
            playing ? Icons.pause : Icons.play_arrow,
            () => player.toggle(release),
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<Duration>(
          key: ValueKey(release.id),
          stream: player.positions,
          initialData: player.position,
          builder: (context, s) {
            final elapsed = s.data?.inMilliseconds ?? 0;
            final active = lineIndex(elapsed, length, lines.length);
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
              children: [
                featureRow(
                  release.title,
                  detail: release.artist,
                  art: RecordArt(
                    track: release.id,
                    color: release.color,
                    radius: 8,
                  ),
                ),
                space(12),
                AnimatedContainer(
                  duration: motion,
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.lyrics_outlined, color: ink),
                          const SizedBox(width: 8),
                          Expanded(
                            child: label('Demo lyrics', color: ink, size: 16),
                          ),
                        ],
                      ),
                      space(20),
                      for (final (i, text) in lines.indexed)
                        Semantics(
                          selected: i == active,
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: length <= 0
                                ? null
                                : () => player.seek(
                                    Duration(
                                      milliseconds: (length * i / lines.length)
                                          .ceil(),
                                    ),
                                  ),
                            child: AnimatedDefaultTextStyle(
                              duration: motion,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.8,
                                height: 1.18,
                                color: i == active
                                    ? const Color(0xff141216)
                                    : const Color(0x8814151b),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(text),
                              ),
                            ),
                          ),
                        ),
                      space(22),
                      LinearProgressIndicator(
                        value: length > 0
                            ? (elapsed / length).clamp(0.0, 1.0)
                            : 0,
                        color: ink,
                        backgroundColor: const Color(0x332a153e),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                ),
                space(16),
                caption(
                  'Tap a line to seek. These original demo lines accompany an instrumental sample.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class SoundPage extends ConsumerWidget {
  const SoundPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(soundProvider);
    final edit = ref.read(soundProvider.notifier);
    final mode = value.mode;
    final cross = mode == TransitionMode.crossfade;
    final names = presets.keys.toList();
    final choice = names.indexWhere(
      (name) =>
          [for (int i = 0; i < 3; i++) presets[name]![i] == value.bands[i]]
              .every((v) => v),
    );
    final gap = mode == TransitionMode.gapless;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sound'),
        actions: [
          TextButton(
            onPressed: () => edit.change(
              mode: TransitionMode.standard,
              fade: 1000,
              bands: presets['Flat'],
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            label('Track transitions', size: 21),
            space(8),
            pills(
              ['Standard', 'Gapless', 'Crossfade'],
              mode.index,
              (i) => edit.change(mode: TransitionMode.values[i]),
            ),
            space(14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 64,
                    child: CustomPaint(painter: _Envelope(mode, value.fade)),
                  ),
                  space(14),
                  if (cross) ...[
                    label(
                      '${(value.fade / 1000).toStringAsFixed(2)} s overlap',
                      size: 17,
                    ),
                    Slider(
                      value: value.fade.toDouble(),
                      min: 250,
                      max: 2000,
                      divisions: 7,
                      semanticFormatterCallback: (n) =>
                          '${n.toInt()} milliseconds',
                      onChanged: (n) => edit.change(fade: n.toInt()),
                    ),
                  ],
                  caption(
                    cross
                        ? 'Fade one sample into the next.'
                        : gap
                        ? 'Join adjacent samples without a pause.'
                        : 'Play one sample at a time.',
                  ),
                ],
              ),
            ),
            space(22),
            label('Equalizer', size: 21),
            space(8),
            pills(names, choice, (i) => edit.change(bands: presets[names[i]])),
            space(14),
            for (final (i, n) in value.bands.indexed) ...[
              Row(
                children: [
                  Expanded(child: label(bandLabels[i])),
                  caption('${n > 0 ? '+' : ''}$n dB'),
                ],
              ),
              Semantics(
                label: bandLabels[i],
                child: Slider(
                  min: -6,
                  max: 6,
                  divisions: 12,
                  value: n.toDouble(),
                  semanticFormatterCallback: (n) => '${n.toInt()} decibels',
                  onChanged: (v) =>
                      edit.change(bands: [...value.bands]..[i] = v.round()),
                ),
              ),
            ],
            space(12),
            caption('Sound settings apply to Sidewave music samples.'),
          ],
        ),
      ),
    );
  }
}

class _Envelope extends CustomPainter {
  final TransitionMode mode;
  final int fade;
  _Envelope(this.mode, this.fade);
  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / 2;
    final delta = mode == TransitionMode.standard
        ? -6.0
        : mode == TransitionMode.gapless
        ? 0.0
        : width * fade / 4200;
    final y = size.height / 2;
    for (int side = 0; side < 2; side++) {
      final paint = Paint()
        ..color = side == 0 ? accent : const Color(0xffa4e5c2)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (double x = 2; x < width + delta; x += 6) {
        final factor = delta > 0
            ? ((width + delta - x) / (2 * delta)).clamp(0.0, 1.0)
            : 1.0;
        final h =
            (5 + 21 * (math.sin(x * .19 + side) * math.cos(x * .028)).abs()) *
            factor;
        final dx = side == 0 ? x : size.width - x;
        canvas.drawLine(Offset(dx, y - h), Offset(dx, y + h), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Envelope old) => old.mode != mode || old.fade != fade;
}

class StatsPage extends ConsumerStatefulWidget {
  const StatsPage({super.key});
  @override
  ConsumerState<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends ConsumerState<StatsPage> {
  int period = 0;
  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(playLogProvider);
    final tracks = ref.watch(musicProvider).tracks;
    final today = DateTime.now();
    final data = PlaySummary(entries, today, week: period == 0);
    final available =
        tracks.where((t) => data.counts.containsKey(t.id)).toList()
          ..sort((a, b) => data.counts[b.id]!.compareTo(data.counts[a.id]!));
    final artists = <String, int>{};
    for (final t in available) {
      artists[t.artist] = (artists[t.artist] ?? 0) + data.counts[t.id]!;
    }
    final byArtist = artists.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final max = data.daily.fold(1, math.max);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    String plays(int n) => '$n ${n == 1 ? 'play' : 'plays'}';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Listening stats'),
        actions: [
          action(
            'Recently played',
            Icons.history,
            () => context.push('/library/history'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            pills(
              ['Last 7 days', 'Last 200 plays'],
              period,
              (i) => setState(() => period = i),
            ),
            space(14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xff513468), Color(0xff2d2837)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label(plays(data.total), size: 32),
                  label(
                    '${data.counts.length} tracks · ${artists.length} artists',
                    weight: FontWeight.w500,
                    size: 15,
                  ),
                  if (period == 0) ...[
                    space(24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (i, n) in data.daily.indexed)
                          Expanded(
                            child: Semantics(
                              label:
                                  '${days[(today.weekday + i) % 7]}, ${plays(n)}',
                              child: ExcludeSemantics(
                                child: Column(
                                  children: [
                                    if (n > 0)
                                      FittedBox(child: label('$n', size: 12)),
                                    space(6),
                                    Container(
                                      width: 16,
                                      height: 4 + 72 * n / max,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(6),
                                        color: n == 0
                                            ? Colors.white24
                                            : i == 6
                                            ? const Color(0xffa4e5c2)
                                            : accent,
                                      ),
                                    ),
                                    space(6),
                                    FittedBox(
                                      child: label(
                                        days[(today.weekday + i) % 7],
                                        size: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            space(22),
            if (available.isEmpty) ...[
              label('No plays in this period', size: 20),
              space(10),
              caption('Play a sample to start your listening chart.'),
              space(20),
              primary('Browse music', () => context.go('/search')),
            ] else ...[
              label('Top artists', size: 21),
              space(8),
              for (final (i, a) in byArtist.take(3).indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      label('${i + 1}', color: accent),
                      const SizedBox(width: 16),
                      Expanded(child: label(a.key)),
                      const SizedBox(width: 8),
                      Flexible(child: caption(plays(a.value))),
                    ],
                  ),
                ),
              space(18),
              label('Top tracks', size: 21),
              for (final t in available)
                featureRow(
                  t.title,
                  detail: t.artist,
                  art: RecordArt(track: t.id, color: t.color, radius: 8),
                  end: Text(
                    '${data.counts[t.id]}×',
                    style: const TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  tap: () => context.push('/home/release/${t.id}'),
                ),
            ],
            space(18),
            caption(
              'Based on up to 200 recent sample starts, including replays. Resuming a paused track does not add a play.',
            ),
          ],
        ),
      ),
    );
  }
}
