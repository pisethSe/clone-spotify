import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import 'catalog.dart';

class ReleaseTile extends ConsumerWidget {
  const ReleaseTile({super.key, required this.release, required this.onOpen});

  final Release release;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(
      savedReleasesProvider.select((ids) => ids.contains(release.id)),
    );
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
      leading: SizedBox.square(
        dimension: 48,
        child: RecordArt(track: release.id, color: release.color, radius: 5),
      ),
      title: Text(
        release.title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        release.artist,
        style: const TextStyle(color: SidewaveColors.muted),
      ),
      onTap: onOpen,
      trailing: IconButton(
        tooltip: saved
            ? 'Remove ${release.title} from library'
            : 'Save ${release.title} to library',
        onPressed: () =>
            ref.read(savedReleasesProvider.notifier).toggle(release.id),
        icon: Icon(
          saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        ),
        color: saved ? SidewaveColors.highlight : SidewaveColors.muted,
      ),
    );
  }
}
