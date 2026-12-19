import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import 'preview_player.dart';
import 'player_preferences.dart';

String playbackSpeedLabel(double speed) =>
    '${speed == speed.truncateToDouble() ? speed.toStringAsFixed(0) : speed}×';

class PlaybackSpeedPage extends ConsumerWidget {
  const PlaybackSpeedPage({super.key});

  static const path = '/now-playing/speed';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speed = ref.watch(previewSpeedProvider);
    final preview = ref.watch(previewPlayerProvider);
    final theme = Theme.of(context);

    void select(double next) {
      if (next == speed) return;
      playerFeedback(ref);
      ref.read(previewSpeedProvider.notifier).select(next);
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/now-playing'),
        ),
        title: const Text('Playback speed'),
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 23,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [Color(0xFF45335D), SidewaveColors.panel],
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.speed_rounded,
                        size: 36,
                        color: SidewaveColors.highlight,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        playbackSpeedLabel(speed),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        speed == 1
                            ? 'Normal speed'
                            : speed < 1
                            ? 'Slower'
                            : 'Faster',
                        style: const TextStyle(color: SidewaveColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 23),
                Semantics(
                  header: true,
                  child: Text(
                    'Speed presets',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                        MediaQuery.textScalerOf(context).scale(16) < 23 ? 3 : 2;
                    final width =
                        (constraints.maxWidth - 8 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final value in musicSpeeds)
                          SizedBox(
                            width: width,
                            child: ChoiceChip(
                              label: Center(
                                child: Text(playbackSpeedLabel(value)),
                              ),
                              showCheckmark: false,
                              selected: value == speed,
                              onSelected: (_) => select(value),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: speed == 1 ? null : () => select(1),
                  child: const Text('Reset to 1×'),
                ),
                if (preview != null) ...[
                  const SizedBox(height: 15),
                  _PreviewAtSpeed(
                    preview: preview,
                    onToggle: () => ref
                        .read(previewPlayerProvider.notifier)
                        .toggle(preview.release),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewAtSpeed extends StatelessWidget {
  const _PreviewAtSpeed({required this.preview, required this.onToggle});

  final AudioPreview preview;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final release = preview.release;
    final playing = preview.status == PreviewStatus.playing;
    final status = switch (preview.status) {
      PreviewStatus.playing => 'Pause sample',
      PreviewStatus.paused => 'Play sample',
      PreviewStatus.loading => 'Loading preview',
      PreviewStatus.unavailable => 'Retry sample',
    };
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: SidewaveColors.panel,
      leading: SizedBox.square(
        dimension: 44,
        child: RecordArt(track: release.id, color: release.color, radius: 8),
      ),
      title: Text(
        release.title,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(release.artist),
      trailing: IconButton(
        tooltip: status,
        onPressed: preview.status == PreviewStatus.loading ? null : onToggle,
        icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
      ),
    );
  }
}
