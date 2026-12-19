import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/feature_page.dart' show choose;
import '../catalog/catalog.dart';
import 'preview_player.dart';
import 'preview_queue_order.dart';
import 'preview_queue_page.dart';

void enqueueTrack(
  BuildContext context,
  WidgetRef ref,
  Release track, {
  required bool next,
}) {
  final current = ref.read(previewPlayerProvider)?.release.id;
  final changed = ref
      .read(previewQueueOrderProvider.notifier)
      .enqueue(track, current: current, next: next);
  final message = changed
      ? next
            ? 'Up next · ${track.title}'
            : 'Added to queue · ${track.title}'
      : current == track.id
      ? 'This sample is already playing.'
      : 'Your queue is full.';
  final router = GoRouter.of(context);
  final onQueue = GoRouterState.of(context).uri.path == PreviewQueuePage.path;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        action: onQueue
            ? null
            : SnackBarAction(
                label: 'View queue',
                onPressed: () => router.push(PreviewQueuePage.path),
              ),
      ),
    );
}

Future<void> queueOptions(
  BuildContext context,
  WidgetRef ref,
  Release track, {
  bool canRemove = false,
}) async {
  final choice = await choose(
    context,
    track.title,
    ['Play next', 'Add to queue', if (canRemove) 'Remove from queue'],
    icons: [
      Icons.queue_play_next_rounded,
      Icons.playlist_add_rounded,
      if (canRemove) Icons.remove_circle_outline_rounded,
    ],
  );
  if (choice == null || !context.mounted) return;
  if (choice != 2) {
    enqueueTrack(context, ref, track, next: choice == 0);
    return;
  }
  final current = ref.read(previewPlayerProvider)?.release.id;
  final previous = ref.read(previewQueueOrderProvider);
  final editor = ref.read(previewQueueOrderProvider.notifier);
  if (!editor.remove(track.id, current: current)) return;
  final after = ref.read(previewQueueOrderProvider);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text('Removed ${track.title}'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (context.mounted &&
                identical(after, ref.read(previewQueueOrderProvider))) {
              editor.restore(previous);
            }
          },
        ),
      ),
    );
}

class QueueModeButton extends StatelessWidget {
  const QueueModeButton({
    super.key,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    isSelected: enabled,
    tooltip: label,
    icon: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Icon(
          icon,
          color: onPressed == null
              ? null
              : enabled
              ? SidewaveColors.green
              : SidewaveColors.muted,
          size: 24,
        ),
        if (enabled)
          const Positioned(
            bottom: -7,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: SidewaveColors.green,
              ),
              child: SizedBox.square(dimension: 4),
            ),
          ),
      ],
    ),
    onPressed: onPressed,
  );
}
