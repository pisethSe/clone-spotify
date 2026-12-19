import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/sample_editor.dart';
import 'preview_player.dart';
import 'preview_queue_order.dart';

class EditQueuePage extends ConsumerWidget {
  const EditQueuePage({super.key});
  static const path = '/now-playing/queue/edit';
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void close() =>
        context.canPop() ? context.pop() : context.go('/now-playing/queue');
    final queue = ref.read(previewQueueOrderProvider);
    return SampleEditor(
      original: queue,
      defaultOrder: queue.source == 'catalog'
          ? ref.read(musicProvider).tracks
          : queue.original ?? queue,
      currentId: ref.watch(
        previewPlayerProvider.select((preview) => preview?.release.id),
      ),
      onClose: close,
      onSave: (_, samples) {
        ref.read(previewQueueOrderProvider.notifier).save(samples);
        close();
      },
    );
  }
}
