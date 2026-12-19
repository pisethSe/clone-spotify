import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import 'discovery.dart';

void hideRecommendation(BuildContext context, WidgetRef ref, Release release) {
  final controller = ref.read(hiddenRecommendationsProvider.notifier);
  controller.hide(release.id);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text('Hidden from recommendations'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            controller.restore(release.id);
          },
        ),
      ),
    );
}

class ManageHidden extends ConsumerWidget {
  const ManageHidden({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hiddenRecommendationsProvider);
    if (hidden.isEmpty) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Hidden recommendations',
      icon: const Icon(Icons.tune_rounded),
      onPressed: () {
        ScaffoldMessenger.of(context).removeCurrentSnackBar();
        final container = ProviderScope.containerOf(context, listen: false);
        showModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          useSafeArea: true,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (context) => UncontrolledProviderScope(
            container: container,
            child: const _HiddenSheet(),
          ),
        );
      },
    );
  }
}

class _HiddenSheet extends ConsumerWidget {
  const _HiddenSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hiddenRecommendationsProvider);
    final byId = {for (final r in ref.watch(musicProvider).tracks) r.id: r};
    final controller = ref.read(hiddenRecommendationsProvider.notifier);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
        children: [
          ListTile(
            title: Text(
              'Hidden tracks',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            trailing: CloseButton(),
          ),
          for (final id in hidden)
            ListTile(
              leading: SizedBox.square(
                dimension: 44,
                child: RecordArt(
                  track: id,
                  color: byId[id]?.color ?? SidewaveColors.panel,
                  radius: 4,
                ),
              ),
              title: Text(byId[id]?.title ?? 'Unavailable track'),
              subtitle: Text(byId[id]?.artist ?? id),
              trailing: IconButton(
                tooltip: 'Restore ${byId[id]?.title ?? id}',
                icon: const Icon(Icons.undo_rounded),
                onPressed: () {
                  controller.restore(id);
                  if (hidden.length == 1) Navigator.pop(context);
                },
              ),
            ),
          if (hidden.length > 1)
            TextButton(
              onPressed: () {
                controller.restoreAll();
                Navigator.pop(context);
              },
              child: const Text('Restore all'),
            ),
        ],
      ),
    );
  }
}

class RecentShelf extends ConsumerWidget {
  const RecentShelf(this.recent, {super.key});
  final List<Release> recent;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      previewPlayerProvider.select(
        (p) => p?.status == PreviewStatus.playing ? p?.release.id : null,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: const Text(
                    'Recently played',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.8,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/library/history'),
                child: const Text(
                  'See all',
                  style: TextStyle(color: SidewaveColors.muted),
                ),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, c) {
              final columns =
                  MediaQuery.textScalerOf(context).scale(14) > 18 ||
                      recent.length == 1
                  ? 1
                  : 2;
              return Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in recent.take(4))
                      SizedBox(
                        width: (c.maxWidth - (columns - 1) * 8) / columns,
                        child: Material(
                          color: const Color(0xff302e30),
                          borderRadius: BorderRadius.circular(6),
                          clipBehavior: Clip.antiAlias,
                          child: Semantics(
                            container: true,
                            button: true,
                            label:
                                '${playing == r.id ? 'Pause' : 'Replay'} ${r.title} by ${r.artist}',
                            child: InkWell(
                              onTap: () => ref
                                  .read(previewPlayerProvider.notifier)
                                  .toggle(r),
                              child: ExcludeSemantics(
                                child: Row(
                                  children: [
                                    SizedBox.square(
                                      dimension: 50,
                                      child: RecordArt(
                                        track: r.id,
                                        color: r.color,
                                        radius: 0,
                                      ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 5,
                                        ),
                                        child: Text(
                                          r.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            letterSpacing: -.25,
                                            height: 1.18,
                                            fontWeight: FontWeight.w700,
                                            color: playing == r.id
                                                ? SidewaveColors.green
                                                : Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class DailyArt extends StatelessWidget {
  const DailyArt(this.lead, {super.key});
  final Release lead;
  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RecordArt(artist: lead.artist, color: lead.color, radius: 0),
            Align(
              alignment: Alignment.bottomLeft,
              child: FractionallySizedBox(
                widthFactor: .84,
                heightFactor: .25,
                child: ColoredBox(
                  color: lead.color,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Text(
                        'Daily Mix',
                        style: TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.5,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DailyCard extends ConsumerWidget {
  const DailyCard(this.mix, {super.key});
  final Discovery mix;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = mix.daily;
    final lead = tracks.first;
    final selected = ref.watch(
      previewQueueOrderProvider.select((q) => q.source == mix.source),
    );
    final current = ref.watch(previewPlayerProvider);
    final playing = selected && current?.status == PreviewStatus.playing;
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final summary = tracks.map((r) => r.artist).toSet().take(3).join(', ');
    void pin() => ref.read(dailySnapshotProvider.notifier).pin(mix);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Material(
        color: Color.lerp(SidewaveColors.canvas, lead.color, .15),
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: () {
            pin();
            context.push('/home/daily');
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: compact ? 66 : 91,
                  child: DailyArt(lead),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MADE FOR YOU',
                        style: TextStyle(
                          color: lead.color,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                          letterSpacing: .7,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Daily Mix',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          letterSpacing: -.7,
                          height: 1.13,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xffdedade),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: playing ? 'Pause Daily Mix' : 'Play Daily Mix',
                  style: IconButton.styleFrom(
                    backgroundColor: SidewaveColors.green,
                    foregroundColor: Colors.black,
                  ),
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 27,
                  ),
                  onPressed: () {
                    pin();
                    ref
                        .read(previewPlayerProvider.notifier)
                        .playFrom(
                          selected && current != null ? current.release : lead,
                          tracks,
                          source: mix.source,
                          title: 'Daily Mix',
                        );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
