import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import 'podcast_catalog.dart';

final savedEpisodesProvider =
    NotifierProvider<SavedEpisodesController, List<String>>(
      SavedEpisodesController.new,
    );

class SavedEpisodesController extends Notifier<List<String>> {
  static const _storageKey = 'sidewave.savedEpisodes.v1';

  @override
  List<String> build() {
    final stored = ref.read(localStoreProvider).read(_storageKey);
    return stored is List
        ? List.unmodifiable(stored.whereType<String>().toSet())
        : const [];
  }

  void toggle(String key) {
    state = List.unmodifiable(
      state.contains(key)
          ? state.where((saved) => saved != key)
          : [key, ...state],
    );
    ref.read(localStoreProvider).write(_storageKey, state);
  }
}

String podcastEpisodeKey(String showId, String episodeId) =>
    '$showId/$episodeId';

Iterable<PodcastEntry> savedEpisodeEntries(Iterable<String> keys) sync* {
  for (final key in keys) {
    final id = key.split('/');
    if (id.length != 2) continue;
    final show = podcastCatalog.where((show) => show.id == id[0]).firstOrNull;
    final episode = show?.episodes
        .where((entry) => entry.id == id[1])
        .firstOrNull;
    if (show != null && episode != null) yield (show: show, episode: episode);
  }
}
