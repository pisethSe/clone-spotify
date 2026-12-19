import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/filter_field.dart';
import '../catalog/catalog.dart';
import '../catalog/release_tile.dart';
import 'playlist_page.dart';

enum ReleaseSort {
  newest('Recently saved', Icons.history_rounded),
  oldest('Oldest first', Icons.schedule_rounded),
  title('Title', Icons.sort_by_alpha_rounded),
  artist('Artist', Icons.person_outline_rounded);

  const ReleaseSort(this.label, this.icon);
  final String label;
  final IconData icon;
}

class SavedReleasesPage extends ConsumerStatefulWidget {
  const SavedReleasesPage({super.key});
  @override
  ConsumerState<SavedReleasesPage> createState() => _SavedReleasesPageState();
}

class _SavedReleasesPageState extends ConsumerState<SavedReleasesPage> {
  String query = '';
  ReleaseSort order = ReleaseSort.newest;

  Future<void> _sort() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showModalBottomSheet<ReleaseSort>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Sort by',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close sort options',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            for (final choice in ReleaseSort.values)
              ListTile(
                leading: Icon(choice.icon),
                title: Text(choice.label),
                selected: order == choice,
                trailing: choice == order
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, choice),
              ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) setState(() => order = selected);
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedReleasesProvider);
    final all = <Release>[
      for (final id in saved)
        ?ref
            .watch(musicProvider)
            .tracks
            .where((item) => item.id == id)
            .firstOrNull,
    ];
    final results = all
        .where(
          (item) =>
              searchKey('${item.title} ${item.artist} ${item.genre}')
                  .contains(query),
        )
        .toList();
    final sorted = switch (order) {
      ReleaseSort.newest => results.reversed.toList(),
      ReleaseSort.oldest => results,
      ReleaseSort.title =>
        results
          ..sort((a, b) => searchKey(a.title).compareTo(searchKey(b.title))),
      ReleaseSort.artist =>
        results
          ..sort((a, b) => searchKey(a.artist).compareTo(searchKey(b.artist))),
    };
    final theme = Theme.of(context);
    final tint = Color.lerp(
      SidewaveColors.ink,
      all.lastOrNull?.color ?? SidewaveColors.highlight,
      .38,
    )!;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: tint,
        scrolledUnderElevation: 0,
        toolbarHeight: 48,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint, SidewaveColors.canvas],
            stops: const [0, .5],
          ),
        ),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Saved releases',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${all.length} ${all.length == 1 ? "release" : "releases"}',
                        style: const TextStyle(color: SidewaveColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox.square(
                  dimension: 80,
                  child: PlaylistCover(releases: all.reversed.toList()),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (all.isEmpty) ...[
              const SizedBox(height: 30),
              const Icon(
                Icons.bookmark_border_rounded,
                size: 44,
                color: SidewaveColors.highlight,
              ),
              const SizedBox(height: 16),
              const Text(
                'Save a release to find it here.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Center(
                child: FilledButton(
                  onPressed: () => context.go('/search'),
                  child: const Text('Browse releases'),
                ),
              ),
            ] else ...[
              FilterField(
                hint: 'Find in saved releases',
                onChanged: (value) => setState(() => query = value),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _sort,
                  icon: const Icon(Icons.swap_vert_rounded, size: 19),
                  label: Text(order.label),
                ),
              ),
              if (sorted.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'No saved releases match your search.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: SidewaveColors.muted),
                  ),
                )
              else
                for (final release in sorted)
                  ReleaseTile(
                    release: release,
                    onOpen: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      context.push('/library/saved/release/${release.id}');
                    },
                  ),
            ],
          ],
        ),
      ),
    );
  }
}
