import 'package:diacritic/diacritic.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';

class PodcastDirectoryPage extends StatefulWidget {
  const PodcastDirectoryPage({super.key});

  static const path = '/search/podcasts';

  @override
  State<PodcastDirectoryPage> createState() => _PodcastDirectoryPageState();
}

class _PodcastDirectoryPageState extends State<PodcastDirectoryPage> {
  final _search = TextEditingController();
  String? _topic;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _normalize(String text) => removeDiacritics(text.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final topics = podcastCatalog.map((show) => show.category).toSet();
    final query = _normalize(_search.text);
    final results = podcastCatalog
        .where(
          (show) =>
              (_topic == null || _topic == show.category) &&
              _normalize('${show.name} ${show.host} ${show.category}')
                  .contains(query),
        )
        .toList();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Browse podcasts'),
        scrolledUnderElevation: 0,
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/search'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search shows or hosts',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear podcast search',
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final topic in [null, ...topics])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(topic ?? 'All topics'),
                      selected: _topic == topic,
                      onSelected: (_) => setState(() => _topic = topic),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (results.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No podcasts match your search.',
                textAlign: TextAlign.center,
                style: TextStyle(color: SidewaveColors.muted),
              ),
            )
          else ...[
            Semantics(
              header: true,
              child: Text(
                'Shows',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 4),
            for (final show in results)
              ListTile(
                minTileHeight: 67,
                contentPadding: EdgeInsets.zero,
                leading: SizedBox.square(
                  dimension: 48,
                  child: PodcastCover(show: show),
                ),
                title: Text(
                  show.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${show.category} · ${show.host}',
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: SidewaveColors.muted,
                ),
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  context.push(
                    '${PodcastDirectoryPage.path}/podcast/${show.id}',
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}
