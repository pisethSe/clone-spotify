import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import 'edit_queue_page.dart';
import 'preview_player.dart';
import 'preview_queue_order.dart';
import 'queue_actions.dart';
import 'sleep_timer.dart';
import 'sleep_timer_page.dart';
import 'player_preferences.dart';
import 'player_motion.dart';

class PreviewQueuePage extends ConsumerWidget {
  const PreviewQueuePage({super.key, this.overlay = false});
  final bool overlay;

  static const path = '/now-playing/queue';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(previewPlayerProvider);
    final queue = ref.watch(previewQueueOrderProvider);
    final timerActive = ref.watch(
      sleepTimerProvider.select((plan) => plan != null),
    );
    final currentIndex = queue.indexWhere(
      (release) => release.id == preview?.release.id,
    );
    final upcoming = queue.skip(currentIndex + 1).toList();
    final earlier = queue.take(currentIndex < 0 ? 0 : currentIndex);

    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(preview == null ? '/home' : '/now-playing');
      }
    }

    void options(Release track) =>
        queueOptions(context, ref, track, canRemove: queue.length > 1);

    void play(Release release) {
      ref.read(previewPlayerProvider.notifier).start(release);
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/now-playing');
      }
    }

    return _QueuePanel(
      overlay: overlay,
      close: back,
      child: Scaffold(
        backgroundColor: const Color(0xff1c1b1f),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          toolbarHeight: 50,
          titleSpacing: 0,
          leading: BackButton(onPressed: back),
          title: Text(
            'Queue',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: MediaQuery.sizeOf(context).width < 355 ? 18 : 22,
            ),
          ),
          scrolledUnderElevation: 0,
          actions: [
            IconButton(
              tooltip: 'Edit queue',
              onPressed: () => context.push(EditQueuePage.path),
              icon: const Icon(Icons.swap_vert_rounded),
            ),
          ],
        ),
        bottomNavigationBar: _QueueFooter(queue: queue, timer: timerActive),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: CustomScrollView(
                slivers: [
                  SliverList.list(
                    children: [
                      if (queue.source != 'catalog')
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                queue.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: SidewaveColors.muted,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: ref
                                  .read(previewQueueOrderProvider.notifier)
                                  .useCatalog,
                              child: const Text('All samples'),
                            ),
                          ],
                        ),
                      if (preview != null) ...[
                        if (!overlay) const _QueueHeading('Current sample'),
                        _CurrentSample(
                          preview: preview,
                          onToggle: () {
                            playerFeedback(ref, impact: true);
                            ref
                                .read(previewPlayerProvider.notifier)
                                .toggle(preview.release);
                          },
                        ),
                        SizedBox(height: overlay ? 9 : 18),
                      ],
                      _QueueHeading(preview == null ? 'Samples' : 'Up next'),
                      if (preview == null)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 9),
                          child: Text(
                            'Choose a sample to start listening.',
                            style: TextStyle(color: SidewaveColors.muted),
                          ),
                        ),
                      if (preview != null && queue.repeat == QueueRepeat.one)
                        const Text(
                          'This sample will repeat.',
                          style: TextStyle(color: SidewaveColors.green),
                        ),
                      if (upcoming.isEmpty && queue.repeat != QueueRepeat.one)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            queue.repeat == QueueRepeat.all && queue.isNotEmpty
                                ? 'Repeats from ${queue.first.title}'
                                : 'You’re at the end of the queue.',
                            style: const TextStyle(color: SidewaveColors.muted),
                          ),
                        ),
                    ],
                  ),
                  SliverReorderableList(
                    key: ValueKey((queue, preview?.release.id)),
                    itemCount: upcoming.length,
                    onReorderStart: (_) => playerFeedback(ref, impact: true),
                    onReorderItem: (from, to) {
                      if (ref.read(previewPlayerProvider)?.release.id !=
                          preview?.release.id) {
                        return;
                      }
                      final moved = ref
                          .read(previewQueueOrderProvider.notifier)
                          .moveUpcoming(queue, preview?.release.id, from, to);
                      if (moved) playerFeedback(ref);
                    },
                    proxyDecorator: (child, index, animation) => Material(
                      elevation: 9,
                      color: const Color(0xff343337),
                      clipBehavior: Clip.antiAlias,
                      borderRadius: BorderRadius.circular(12),
                      child: child,
                    ),
                    itemBuilder: (_, index) {
                      final release = upcoming[index];
                      return _QueueRow(
                        key: ValueKey(release.id),
                        release: release,
                        onTap: () => play(release),
                        options: () => options(release),
                        handle: index,
                      );
                    },
                  ),
                  if (earlier.isNotEmpty) ...[
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(top: 21),
                        child: _QueueHeading('Earlier in queue'),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: earlier.length,
                      itemBuilder: (_, index) {
                        final release = queue[index];
                        return _QueueRow(
                          release: release,
                          onTap: () => play(release),
                          options: () => options(release),
                        );
                      },
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueHeading extends StatelessWidget {
  const _QueueHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class _CurrentSample extends StatelessWidget {
  const _CurrentSample({required this.preview, required this.onToggle});

  final AudioPreview preview;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final release = preview.release;
    final playing = preview.status == PreviewStatus.playing;
    final loading = preview.status == PreviewStatus.loading;
    final status = switch (preview.status) {
      PreviewStatus.playing => 'Playing',
      PreviewStatus.paused => 'Paused',
      PreviewStatus.loading => 'Loading preview',
      PreviewStatus.unavailable => 'Preview unavailable',
    };
    final action = switch (preview.status) {
      PreviewStatus.playing => 'Pause sample',
      PreviewStatus.paused => 'Play sample',
      PreviewStatus.loading => 'Loading preview',
      PreviewStatus.unavailable => 'Retry sample',
    };
    return ListTile(
      tileColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      horizontalTitleGap: 9,
      leading: SizedBox.square(
        dimension: 42,
        child: RecordArt(track: release.id, color: release.color, radius: 9),
      ),
      title: Text(
        release.title,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: SidewaveColors.green,
        ),
      ),
      subtitle: Text(
        '${release.artist} · $status',
        style: const TextStyle(color: SidewaveColors.muted),
      ),
      trailing: IconButton.filled(
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        ),
        tooltip: action,
        onPressed: loading ? null : onToggle,
        icon: PlayerAction(
          active: playing,
          child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        ),
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    super.key,
    this.handle,
    required this.release,
    required this.onTap,
    required this.options,
  });
  final int? handle;
  final VoidCallback options;

  final Release release;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 2),
    minTileHeight: 60,
    horizontalTitleGap: 9,
    leading: SizedBox.square(
      dimension: 42,
      child: RecordArt(track: release.id, color: release.color, radius: 8),
    ),
    title: Text(
      release.title,
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: Text(
      release.artist,
      style: const TextStyle(color: SidewaveColors.muted),
    ),
    onTap: onTap,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Queue options for ${release.title}',
          icon: const Icon(
            Icons.more_horiz_rounded,
            color: SidewaveColors.muted,
          ),
          onPressed: options,
        ),
        if (handle != null)
          ReorderableDragStartListener(
            index: handle!,
            child: Semantics(
              label: 'Move ${release.title}',
              child: const SizedBox.square(
                dimension: 44,
                child: Icon(
                  Icons.drag_handle_rounded,
                  color: SidewaveColors.muted,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _QueuePanel extends ConsumerStatefulWidget {
  const _QueuePanel({
    required this.overlay,
    required this.close,
    required this.child,
  });
  final Widget child;
  final bool overlay;
  final VoidCallback close;

  @override
  ConsumerState<_QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends ConsumerState<_QueuePanel>
    with SingleTickerProviderStateMixin {
  late bool expanded;
  late final AnimationController _extent;

  @override
  void initState() {
    super.initState();
    expanded = ref.read(playerPreferencesProvider).expandedQueue;
    _extent = AnimationController(
      vsync: this,
      value: expanded ? 1 : compactQueue,
    );
  }

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  void snap(QueueStop stop) {
    if (stop == QueueStop.closed) {
      widget.close();
      return;
    }
    final target = stop == QueueStop.expanded;
    if (target != expanded) {
      playerFeedback(ref);
      setState(() => expanded = target);
      ref
          .read(playerPreferencesProvider.notifier)
          .change(expandedQueue: target);
    }
    _extent.animateTo(
      target ? 1 : compactQueue,
      curve: Curves.easeOutCubic,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 235),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.overlay) return widget.child;
    final padding = MediaQuery.paddingOf(context);
    return SafeArea(
      bottom: false,
      minimum: const EdgeInsets.only(top: 12),
      child: LayoutBuilder(
        builder: (context, box) {
          final height = box.maxHeight;
          final minHeight = (padding.bottom + 236).clamp(0.0, height);
          final short = height < 450;
          void toggle() =>
              snap(expanded ? QueueStop.compact : QueueStop.expanded);
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.close,
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedBuilder(
                  animation: _extent,
                  child: Material(
                    color: const Color(0xff1c1b1f),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        if (!short)
                          Semantics(
                            button: true,
                            label: expanded ? 'Collapse queue' : 'Expand queue',
                            onTap: toggle,
                            child: GestureDetector(
                              excludeFromSemantics: true,
                              behavior: HitTestBehavior.opaque,
                              onTap: toggle,
                              onVerticalDragStart: (_) => _extent.stop(),
                              onVerticalDragUpdate: (d) {
                                _extent.value =
                                    (_extent.value - d.delta.dy / height).clamp(
                                      .31,
                                      1,
                                    );
                              },
                              onVerticalDragCancel: () => snap(
                                expanded
                                    ? QueueStop.expanded
                                    : QueueStop.compact,
                              ),
                              onVerticalDragEnd: (d) => snap(
                                settleQueue(
                                  _extent.value,
                                  d.primaryVelocity ?? 0,
                                  wasExpanded: expanded,
                                ),
                              ),
                              child: SizedBox(
                                height: 44,
                                width: double.infinity,
                                child: Center(
                                  child: Container(
                                    width: 38,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: Colors.white38,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Expanded(child: widget.child),
                      ],
                    ),
                  ),
                  builder: (_, child) => SizedBox(
                    height: short
                        ? height
                        : (_extent.value * height).clamp(minHeight, height),
                    child: child,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QueueFooter extends ConsumerWidget {
  const _QueueFooter({required this.queue, required this.timer});
  final PlaybackQueue queue;
  final bool timer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(previewPlayerProvider.notifier);
    final repeat = queue.repeat;
    final label = switch (repeat) {
      QueueRepeat.off => 'Repeat off',
      QueueRepeat.one => 'Repeat one',
      QueueRepeat.all => 'Repeat all',
    };
    Widget control(
      String title,
      String hint,
      IconData icon,
      bool on,
      VoidCallback? press,
    ) {
      final color = on ? SidewaveColors.green : Colors.white;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Tooltip(
            message: hint,
            child: Semantics(
              button: true,
              label: hint,
              selected: on,
              enabled: press != null,
              onTap: press,
              child: ExcludeSemantics(
                child: Material(
                  borderRadius: BorderRadius.circular(10),
                  color: Colors.white.withValues(alpha: .075),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: press,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 23,
                            color: press == null ? Colors.white38 : color,
                          ),
                          if (MediaQuery.textScalerOf(context).scale(12) <
                              18) ...[
                            const SizedBox(height: 3),
                            Text(
                              title,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: press == null ? Colors.white38 : color,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(11, 6, 11, 10),
      child: Row(
        children: [
          control(
            'Shuffle',
            queue.shuffled ? 'Turn off shuffle' : 'Shuffle',
            Icons.shuffle_rounded,
            queue.shuffled,
            queue.length < 2
                ? null
                : () {
                    playerFeedback(ref);
                    player.setShuffle(!queue.shuffled);
                  },
          ),
          control(
            'Repeat',
            label,
            repeat == QueueRepeat.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            repeat != QueueRepeat.off,
            () {
              playerFeedback(ref);
              player.setRepeat(
                QueueRepeat.values[(repeat.index + 1) %
                    QueueRepeat.values.length],
              );
            },
          ),
          control(
            'Timer',
            timer ? 'Sleep timer active' : 'Sleep timer',
            timer ? Icons.bedtime_rounded : Icons.bedtime_outlined,
            timer,
            () => context.push(SleepTimerPage.path),
          ),
        ],
      ),
    );
  }
}
