import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../catalog/release_tile.dart';
import '../player/listening_history.dart';

class RecentlyPlayedPage extends ConsumerWidget {
  const RecentlyPlayedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(listeningHistoryProvider);
    final releases = {
      for (final release in ref.watch(musicProvider).tracks)
        release.id: release,
    };
    final entries = [
      for (final entry in history)
        if (releases[entry.releaseId] case final release?)
          (release: release, playedAt: entry.playedAt),
    ];
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);

    String dateLabel(DateTime day) {
      if (DateUtils.isSameDay(day, today)) return 'Today';
      if (DateUtils.isSameDay(day, yesterday)) return 'Yesterday';
      return MaterialLocalizations.of(context).formatShortDate(day);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recently played'),
        actions: [
          IconButton(
            tooltip: 'Friend activity',
            onPressed: () => context.push('/friend-activity'),
            icon: const Icon(Icons.people_alt_outlined),
          ),
          IconButton(
            tooltip: 'Listening stats',
            onPressed: () => context.push('/listening-stats'),
            icon: const Icon(Icons.bar_chart_rounded),
          ),
        ],
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/library'),
        ),
        scrolledUnderElevation: 0,
      ),
      body: entries.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(24, 54, 24, 24),
              children: [
                const Icon(
                  Icons.history_rounded,
                  size: 52,
                  color: SidewaveColors.highlight,
                ),
                const SizedBox(height: 16),
                Text(
                  'Nothing played yet',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Play a music sample to find it here later.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: SidewaveColors.muted),
                ),
                const SizedBox(height: 18),
                Center(
                  child: FilledButton(
                    onPressed: () => context.go('/search'),
                    child: const Text('Browse releases'),
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final (:release, :playedAt) = entries[index];
                final startsGroup =
                    index == 0 ||
                    !DateUtils.isSameDay(entries[index - 1].playedAt, playedAt);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (startsGroup)
                      Padding(
                        padding: EdgeInsets.only(
                          top: index == 0 ? 0 : 16,
                          bottom: 6,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            dateLabel(playedAt),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: SidewaveColors.muted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ReleaseTile(
                      release: release,
                      onOpen: () => context.push(
                        '/library/history/release/${release.id}',
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
