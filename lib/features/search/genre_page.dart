import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog/music_catalog.dart';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/release_tile.dart';
import 'music_genres.dart';

class GenrePage extends ConsumerWidget {
  const GenrePage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final releases = groupByGenre(ref.watch(musicProvider).tracks)[slug] ?? [];
    final featured = releases.firstOrNull;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: featured == null ? const Text('Genre') : null,
        scrolledUnderElevation: 0,
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/search'),
        ),
      ),
      body: featured == null
          ? const Center(child: Text('This genre is unavailable.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color.lerp(SidewaveColors.ink, featured.color, .33)!,
                        SidewaveColors.panel,
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            featured.genre,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox.square(
                        dimension: 82,
                        child: RecordArt(
                          track: featured.id,
                          color: featured.color,
                          rotation: -.28,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Semantics(
                  header: true,
                  child: Text(
                    'Releases',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                for (final release in releases)
                  ReleaseTile(
                    release: release,
                    onOpen: () => context.push(
                      '/search/genre/$slug/release/${release.id}',
                    ),
                  ),
              ],
            ),
    );
  }
}
