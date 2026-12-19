import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/local_store.dart';
import '../../core/theme/sidewave_theme.dart';
import '../account/account.dart';
import 'search_activity.dart';
import 'search_engine.dart';

final recentSearchesProvider = NotifierProvider<RecentSearches, List<String>>(
  RecentSearches.new,
);

class RecentSearches extends Notifier<List<String>> {
  static const _key = 'sidewave.searches.v1';
  @override
  List<String> build() {
    final data = ref.read(localStoreProvider).read(_key);
    return data is List
        ? List.unmodifiable(
            data
                .whereType<String>()
                .where((q) => q.trim().isNotEmpty && q.length <= 120)
                .take(12),
          )
        : const [];
  }

  void remember(String text) {
    if (ref.read(pauseSearchProvider)) return;
    final query = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (query.isEmpty || query.length > 120) return;
    _write([
      query,
      ...state
          .where((old) => normalizeQuery(old) != normalizeQuery(query))
          .take(11),
    ]);
  }

  void remove(String query) => _write(state.where((q) => q != query));
  void clear() {
    _write([]);
    ref.read(searchActivityProvider.notifier).clear();
  }

  void _write(Iterable<String> terms) {
    state = List.unmodifiable(terms);
    ref.read(localStoreProvider).write(_key, state);
  }
}

class RecentSearchesPage extends ConsumerWidget {
  const RecentSearchesPage({super.key});
  static const path = '/search/recent';
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terms = ref.watch(recentSearchesProvider);
    final paused = ref.watch(pauseSearchProvider);
    final signedIn = ref.watch(localStoreProvider) is AccountStore;
    final activity = ref.watch(searchActivityProvider);
    final history = ref.read(recentSearchesProvider.notifier);
    void back() => context.canPop() ? context.pop() : context.go('/search');
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: back),
        title: const Text('Recent searches'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pause search history'),
            value: paused,
            onChanged: ref.read(pauseSearchProvider.notifier).setPaused,
          ),
          if (signedIn)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Contribute to trending searches'),
              subtitle: Text(
                paused
                    ? 'Paused with your search history. Switch off to remove earlier contributions.'
                    : 'Share selected track IDs and dates for weekly trends. Switch off to remove your contributions.',
              ),
              value: activity.enabled,
              onChanged: ref.read(searchActivityProvider.notifier).enable,
            ),
          if (terms.isEmpty) ...[
            const SizedBox(height: 50),
            const Icon(
              Icons.history_rounded,
              color: SidewaveColors.highlight,
              size: 52,
            ),
            const SizedBox(height: 18),
            Text(
              'No recent searches',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              paused
                  ? 'Search history is paused.'
                  : signedIn
                  ? 'Searches from this session will appear here.'
                  : 'Your searches on this device will appear here.',
              style: const TextStyle(color: SidewaveColors.muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Center(
              child: FilledButton(
                onPressed: back,
                child: const Text('Back to Search'),
              ),
            ),
          ] else ...[
            for (final term in terms)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: SidewaveColors.panel,
                  foregroundColor: SidewaveColors.muted,
                  child: Icon(Icons.history_rounded),
                ),
                title: Text(
                  term,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  history.remember(term);
                  if (context.canPop()) {
                    context.pop(term);
                  } else {
                    context.go(
                      Uri(
                        path: '/search',
                        queryParameters: {'q': term},
                      ).toString(),
                    );
                  }
                },
                trailing: IconButton(
                  tooltip: 'Remove $term',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => history.remove(term),
                ),
              ),
            const SizedBox(height: 18),
            Center(
              child: OutlinedButton(
                onPressed: () async {
                  final clear = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      scrollable: true,
                      title: const Text('Clear recent searches?'),
                      content: Text(
                        activity.enabled
                            ? 'This clears recent searches and the track selections you contributed to trends.'
                            : 'This removes your search history from this device.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(
                            'Clear all',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (clear == true && context.mounted) history.clear();
                },
                child: const Text('Clear recent searches'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
