import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import 'preview_player.dart';
import 'player_motion.dart';
import 'preview_queue_order.dart';
import 'player_preferences.dart';

class MiniPreviewBar extends ConsumerWidget {
  const MiniPreviewBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(previewPlayerProvider);
    if (preview == null) return const SizedBox.shrink();

    final player = ref.read(previewPlayerProvider.notifier);
    final release = preview.release;
    final status = preview.status;
    final tight =
        MediaQuery.sizeOf(context).width < 365 &&
        MediaQuery.textScalerOf(context).scale(13) > 17;

    void expand() {
      if (ModalRoute.isCurrentOf(context) == false) return;
      playerFeedback(ref);
      context.push('/now-playing');
    }

    return GestureDetector(
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -100) expand();
      },
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        final step = v < 0 ? 1 : -1;
        if (v.abs() > 140 &&
            ref.read(previewQueueOrderProvider).destination(release.id, step) !=
                null) {
          playerFeedback(ref);
          player.skip(step);
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
        child: Material(
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 320),
          color: Color.lerp(SidewaveColors.panel, release.color, .23),
          borderRadius: BorderRadius.circular(7),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      label: 'Open Now Playing',
                      child: InkWell(
                        onTap: expand,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 7, 0, 7),
                          child: TrackChange(
                            track: release.id,
                            child: Row(
                              children: [
                                if (!tight)
                                  SizedBox.square(
                                    dimension: 37,
                                    child: RecordArt(
                                      track: release.id,
                                      color: release.color,
                                      radius: 8,
                                    ),
                                  ),
                                if (!tight) const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        release.title,
                                        maxLines: tight ? 2 : 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        status == PreviewStatus.unavailable
                                            ? 'Preview unavailable'
                                            : release.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SidewaveColors.muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Listening devices',
                    onPressed: () => context.push('/devices'),
                    icon: const Icon(Icons.devices_outlined, size: 21),
                  ),
                  if (status == PreviewStatus.loading)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox.square(
                        dimension: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading preview',
                        ),
                      ),
                    )
                  else
                    IconButton(
                      tooltip: status == PreviewStatus.playing
                          ? 'Pause preview'
                          : status == PreviewStatus.unavailable
                          ? 'Retry preview'
                          : 'Play preview',
                      onPressed: () {
                        playerFeedback(ref, impact: true);
                        player.toggle(release);
                      },
                      icon: PlayerAction(
                        active: status == PreviewStatus.playing,
                        child: Icon(
                          status == PreviewStatus.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Close preview',
                    onPressed: player.dismiss,
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
              if (status == PreviewStatus.playing ||
                  status == PreviewStatus.paused)
                StreamBuilder<Duration>(
                  stream: player.positions,
                  initialData: player.position,
                  builder: (context, snapshot) {
                    final total = player.duration?.inMilliseconds ?? 0;
                    final elapsed = snapshot.data?.inMilliseconds ?? 0;
                    return ExcludeSemantics(
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        value: total > 0
                            ? (elapsed / total).clamp(0.0, 1.0)
                            : 0,
                        color: release.color,
                        backgroundColor: SidewaveColors.line,
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
