import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/storage/local_store.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../catalog/music_catalog.dart';

final trendingTracksProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  if (!ref.watch(musicProvider).online) return const [];
  final client = http.Client();
  ref.onDispose(client.close);
  final response = await client
      .get(apiOrigin().resolve('/_api/catalog/trends'))
      .timeout(const Duration(seconds: 5));
  if (response.statusCode != 200) return const [];
  final rows = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  return (rows['ids'] as List).whereType<String>().take(8).toList();
});

final pauseSearchProvider = NotifierProvider<PauseSearch, bool>(
  PauseSearch.new,
);

class PauseSearch extends Notifier<bool> {
  static const key = 'sidewave.searchPause.v1';
  @override
  bool build() => ref.watch(localStoreProvider).read(key) == true;
  void setPaused(bool value) {
    state = value;
    ref.read(localStoreProvider).write(key, value);
  }
}

typedef SearchPick = ({String id, DateTime at});
typedef SearchActivity = ({bool enabled, List<SearchPick> picks});
final searchActivityProvider =
    NotifierProvider<SearchActivityController, SearchActivity>(
      SearchActivityController.new,
    );

class SearchActivityController extends Notifier<SearchActivity> {
  static const key = 'sidewave.searchActivity.v1';
  @override
  SearchActivity build() {
    final store = ref.watch(localStoreProvider);
    final raw = store.read(key);
    if (store is! AccountStore ||
        raw is! Map ||
        raw['enabled'] != true ||
        raw['picks'] is! List) {
      return (enabled: false, picks: const []);
    }
    final picks = <SearchPick>[];
    for (final item in (raw['picks'] as List).whereType<Map>()) {
      if (item case {'id': final String id, 'at': final String timestamp}) {
        final time = DateTime.tryParse(timestamp);
        if (time != null) picks.add((id: id, at: time.toUtc()));
      }
    }
    return (enabled: true, picks: picks);
  }

  void enable(bool value) {
    if (ref.read(localStoreProvider) is! AccountStore ||
        value == state.enabled) {
      return;
    }
    _save(value, []);
  }

  void clear() {
    if (state.picks.isNotEmpty) _save(state.enabled, []);
  }

  // Only a deliberate tap on a matching public release can contribute.
  void selected(String id) {
    if (!state.enabled ||
        ref.read(pauseSearchProvider) ||
        !ref.read(musicProvider).tracks.any((r) => r.id == id)) {
      return;
    }
    final now = DateTime.now().toUtc();
    final cutoff = now.subtract(const Duration(days: 7));
    _save(true, [
      (id: id, at: now),
      ...state.picks.where((p) => p.id != id && p.at.isAfter(cutoff)).take(11),
    ]);
  }

  void _save(bool enabled, List<SearchPick> picks) {
    state = (enabled: enabled, picks: picks);
    ref.read(localStoreProvider).write(key, {
      'enabled': enabled,
      'picks': [
        for (final p in picks) {'id': p.id, 'at': p.at.toIso8601String()},
      ],
    });
  }
}
