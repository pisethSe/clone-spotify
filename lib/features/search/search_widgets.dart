import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../home/discovery.dart';
import '../player/preview_player.dart';
import 'search_activity.dart';
import 'search_engine.dart';

class QueryChips extends StatelessWidget {
  const QueryChips({
    super.key,
    required this.terms,
    required this.onPick,
    this.icon = Icons.north_west_rounded,
  });
  final Iterable<String> terms;
  final ValueChanged<String> onPick;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final term in terms)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xff2c2b2e),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                ),
                onPressed: () => onPick(term),
                child: Semantics(
                  excludeSemantics: true,
                  label: 'Search for $term',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: SidewaveColors.green, size: 17),
                      const SizedBox(width: 7),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: width * .57),
                        child: RichText(
                          textScaler: MediaQuery.textScalerOf(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          text: TextSpan(
                            text: term,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SearchIdeas extends ConsumerWidget {
  const SearchIdeas({super.key, required this.onPick});
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicProvider);
    final hidden = ref.watch(hiddenRecommendationsProvider);
    final ordered = ref.watch(discoveryProvider).home;
    final trendIds =
        ref.watch(trendingTracksProvider).asData?.value ?? const <String>[];
    final byId = {for (final r in music.tracks) r.id: r};
    final trends = [
      for (final id in trendIds)
        if (!hidden.contains(id)) ?byId[id]?.title,
    ];
    final ideas = trends.isEmpty
        ? ordered.map((r) => r.artist).toSet().take(5)
        : trends;
    final moods = {
      for (final mood in Mood.values) mood: mood.tracks(music.tracks),
    }..removeWhere((mood, rows) => rows.isEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ideas.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    trends.isEmpty ? 'Suggested searches' : 'Trending searches',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              if (trends.isNotEmpty)
                IconButton(
                  tooltip: 'About trending searches',
                  icon: const Icon(Icons.info_outline_rounded, size: 20),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      scrollable: true,
                      title: const Text('Trending searches'),
                      content: const Text(
                        'These tracks were opened from Search by at least three participating listeners in the last seven days. Manage participation in Recent searches.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          QueryChips(
            terms: ideas,
            onPick: onPick,
            icon: trends.isEmpty
                ? Icons.search_rounded
                : Icons.trending_up_rounded,
          ),
          const SizedBox(height: 16),
        ],
        if (moods.isNotEmpty) ...[
          Semantics(
            header: true,
            child: Text(
              'Browse by mood',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in moods.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _MoodCard(entry.key, entry.value.first),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard(this.mood, this.lead);
  final Mood mood;
  final Release lead;
  @override
  Widget build(BuildContext context) {
    final color = switch (mood) {
      Mood.focus => const Color(0xff344f97),
      Mood.unwind => const Color(0xff08664f),
      Mood.energy => const Color(0xffb32958),
      Mood.lateNight => const Color(0xff69368f),
    };
    final large = MediaQuery.textScalerOf(context).scale(16) > 23;
    return Material(
      borderRadius: BorderRadius.circular(9),
      clipBehavior: Clip.antiAlias,
      color: color,
      child: InkWell(
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          context.push('/search/mood/${mood.name}');
        },
        child: SizedBox(
          width: large ? 210 : 148,
          height: large ? 125 : 91,
          child: Stack(
            children: [
              Positioned(
                right: -8,
                bottom: -7,
                child: Transform.rotate(
                  angle: .28,
                  child: SizedBox.square(
                    dimension: large ? 62 : 57,
                    child: RecordArt(
                      track: lead.id,
                      color: lead.color,
                      radius: 4,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 11,
                right: 7,
                child: Text(
                  mood.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.65,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TopTrack extends ConsumerWidget {
  const TopTrack(
    this.release, {
    super.key,
    required this.onOpen,
    required this.onPlay,
  });
  final Release release;
  final VoidCallback onOpen, onPlay;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(previewPlayerProvider);
    final active =
        player?.status == PreviewStatus.playing &&
        player?.release.id == release.id;
    final saved = ref.watch(savedReleasesProvider).contains(release.id);
    final moods = Mood.values.where((m) => m.genres.contains(release.genre));
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Top result',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Material(
          color: Color.lerp(SidewaveColors.canvas, release.color, .19),
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: compact ? 72 : 96,
                      child: RecordArt(
                        track: release.id,
                        color: release.color,
                        radius: 5,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            release.title,
                            style: const TextStyle(
                              fontSize: 20,
                              letterSpacing: -.6,
                              fontWeight: FontWeight.w800,
                              height: 1.14,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            release.artist,
                            style: const TextStyle(color: Color(0xffeae6ec)),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 7,
                            children: [
                              IconButton.filled(
                                tooltip: active
                                    ? 'Pause ${release.title}'
                                    : 'Play ${release.title}',
                                style: IconButton.styleFrom(
                                  backgroundColor: SidewaveColors.green,
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: () {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  if (!active) onPlay();
                                  ref
                                      .read(previewPlayerProvider.notifier)
                                      .toggle(release);
                                },
                                icon: Icon(
                                  active
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 26,
                                ),
                              ),
                              IconButton(
                                tooltip: saved
                                    ? 'Remove ${release.title} from library'
                                    : 'Save ${release.title} to library',
                                color: saved
                                    ? SidewaveColors.green
                                    : Colors.white,
                                icon: Icon(
                                  saved
                                      ? Icons.check_circle
                                      : Icons.add_circle_outline,
                                ),
                                onPressed: () => ref
                                    .read(savedReleasesProvider.notifier)
                                    .toggle(release.id),
                              ),
                            ],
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
        if (moods.isNotEmpty) ...[
          const SizedBox(height: 19),
          Text(
            'Moods for this track',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final m in moods)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _MoodCard(
                      m,
                      m.tracks(ref.watch(musicProvider).tracks).first,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
      ],
    );
  }
}
