import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/filter_field.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/artist_mark.dart';
import '../onboarding/listening_preferences.dart';

class ArtistDirectoryPage extends ConsumerStatefulWidget {
  const ArtistDirectoryPage({super.key});
  static const path = '/search/artists';
  @override
  ConsumerState<ArtistDirectoryPage> createState() =>
      _ArtistDirectoryPageState();
}

class _ArtistDirectoryPageState extends ConsumerState<ArtistDirectoryPage> {
  String query = '';
  String filter = 'All';
  @override
  Widget build(BuildContext context) {
    final follows = ref.watch(
      listeningPreferencesProvider.select((p) => p.artists),
    );
    final results = ref
        .watch(musicProvider)
        .artists
        .where(
          (artist) =>
              (filter == 'All' ||
                  follows.contains(artist.name) == (filter == 'Following')) &&
              searchKey('${artist.name} ${artist.genre}').contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Browse artists'),
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/search'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          FilterField(
            hint: 'Find an artist or genre',
            onChanged: (value) => setState(() => query = value),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in ['All', 'Discover', 'Following'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(option),
                      selected: filter == option,
                      onSelected: (_) => setState(() => filter = option),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Text(
                query.isNotEmpty
                    ? 'No artists match your search.'
                    : filter == 'Following'
                    ? 'Follow an artist to see them here.'
                    : 'You follow every artist in the catalog.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: SidewaveColors.muted),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, box) {
                final columns = MediaQuery.textScalerOf(context).scale(16) > 25
                    ? 1
                    : (box.maxWidth / 134).floor().clamp(1, 4);
                final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 20,
                  children: [
                    for (final artist in results)
                      SizedBox(
                        width: width,
                        child: ArtistCard(
                          artist: artist,
                          following: follows.contains(artist.name),
                          onFollow: () => ref
                              .read(listeningPreferencesProvider.notifier)
                              .toggleArtist(artist.name),
                          onOpen: () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            context.push('/search/artist/${artist.id}');
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class ArtistCard extends StatelessWidget {
  const ArtistCard({
    super.key,
    required this.artist,
    required this.following,
    required this.onFollow,
    required this.onOpen,
  });
  final Artist artist;
  final bool following;
  final VoidCallback onFollow;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Stack(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onOpen,
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                ArtistMark(artist: artist, size: 116),
                const SizedBox(height: 10),
                Text(
                  artist.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  artist.genre,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: SidewaveColors.muted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 76,
          right: 0,
          child: IconButton.filled(
            tooltip: '${following ? "Unfollow" : "Follow"} ${artist.name}',
            style: IconButton.styleFrom(
              backgroundColor: following
                  ? SidewaveColors.highlight
                  : SidewaveColors.panel,
              foregroundColor: following
                  ? SidewaveColors.ink
                  : SidewaveColors.text,
              side: const BorderSide(color: SidewaveColors.canvas, width: 3),
            ),
            icon: Icon(
              following ? Icons.check_rounded : Icons.add_rounded,
              size: 21,
            ),
            onPressed: onFollow,
          ),
        ),
      ],
    ),
  );
}
