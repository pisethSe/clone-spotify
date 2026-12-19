import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import 'podcast_catalog.dart';
import 'podcast_cover.dart';

class PodcastEntryTile extends StatelessWidget {
  const PodcastEntryTile({
    super.key,
    required this.entry,
    required this.onTap,
    this.showDate = false,
  });

  final PodcastEntry entry;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final (:show, :episode) = entry;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: SidewaveColors.panel,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      leading: SizedBox.square(dimension: 48, child: PodcastCover(show: show)),
      title: Text(
        episode.title,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            show.name,
            style: const TextStyle(color: SidewaveColors.highlight),
          ),
          if (showDate)
            Text(
              formatPodcastDate(context, episode.date),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: SidewaveColors.muted),
            ),
          const SizedBox(height: 3),
          Text(
            episode.notes,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: SidewaveColors.muted),
          ),
        ],
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: SidewaveColors.muted,
      ),
      onTap: onTap,
    );
  }
}
