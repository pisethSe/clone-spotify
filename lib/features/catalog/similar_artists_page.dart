import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../onboarding/listening_preferences.dart';
import 'music_catalog.dart';
import 'artist_mark.dart';

const _related = {
  'nova-lane': ['violet-relay', 'june-harbor', 'orchard-vale'],
  'orchard-vale': ['west-of-arden', 'nova-lane', 'june-harbor'],
  'saint-static': ['mare-sol', 'violet-relay', 'olive-coast'],
  'mare-sol': ['olive-coast', 'saint-static', 'nova-lane'],
  'violet-relay': ['nova-lane', 'june-harbor', 'saint-static'],
  'west-of-arden': ['orchard-vale', 'violet-relay', 'nova-lane'],
  'olive-coast': ['mare-sol', 'june-harbor', 'saint-static'],
  'june-harbor': ['nova-lane', 'olive-coast', 'violet-relay'],
};

class SimilarArtistsPage extends ConsumerWidget {
  const SimilarArtistsPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final origin = GoRouterState.of(context).uri.pathSegments.first;
    final available = ref.watch(musicProvider).artists;
    final source = available.where((a) => a.id == id).firstOrNull;
    final suggestions = <String>{
      ...?_related[id],
      for (final artist in available)
        if (artist.genre == source?.genre) artist.id,
      for (final artist in available) artist.id,
    }.where((key) => key != id && available.any((a) => a.id == key)).take(3);
    final follows = ref.watch(
      listeningPreferencesProvider.select((prefs) => prefs.artists),
    );
    final tint = Color.lerp(
      SidewaveColors.panel,
      source?.color ?? SidewaveColors.highlight,
      .26,
    )!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Similar artists'),
        backgroundColor: tint,
        scrolledUnderElevation: 0,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint, SidewaveColors.canvas],
            stops: const [0, .45],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: [
            if (source == null)
              const Text('This artist is unavailable.')
            else ...[
              Row(
                children: [
                  ArtistMark(artist: source, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'More like',
                          style: TextStyle(color: SidewaveColors.muted),
                        ),
                        Text(
                          source.name,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (final relatedId in suggestions)
                Builder(
                  builder: (context) {
                    final artist = available.firstWhere(
                      (artist) => artist.id == relatedId,
                    );
                    final following = follows.contains(artist.name);
                    return Column(
                      children: [
                        const Divider(color: SidewaveColors.line, height: 1),
                        Row(
                          children: [
                            Expanded(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                leading: ArtistMark(artist: artist, size: 52),
                                title: Text(
                                  artist.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                subtitle: Text(
                                  artist.genre,
                                  style: const TextStyle(
                                    color: SidewaveColors.muted,
                                  ),
                                ),
                                onTap: () => context.push(
                                  '/$origin/artist/${artist.id}',
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip:
                                  '${following ? "Unfollow" : "Follow"} ${artist.name}',
                              icon: Icon(
                                following
                                    ? Icons.check_circle_rounded
                                    : Icons.add_circle_outline_rounded,
                                color: following
                                    ? SidewaveColors.highlight
                                    : SidewaveColors.text,
                              ),
                              onPressed: () => ref
                                  .read(listeningPreferencesProvider.notifier)
                                  .toggleArtist(artist.name),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            artist.bio,
                            style: const TextStyle(
                              color: SidewaveColors.muted,
                              height: 1.4,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}
