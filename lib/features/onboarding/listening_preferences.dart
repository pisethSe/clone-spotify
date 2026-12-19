import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/music_catalog.dart';
import '../podcasts/podcast_catalog.dart';

enum PreferenceKind {
  artist(3),
  podcast(0);

  const PreferenceKind(this.minimum);
  final int minimum;
}

typedef Preference = ({
  String name,
  String category,
  String initials,
  Color color,
});

final artistChoicesProvider = Provider<List<Preference>>(
  (ref) => List<Preference>.unmodifiable(
    ref
        .watch(musicProvider)
        .artists
        .map(
          (artist) => (
            name: artist.name,
            category: artist.genre,
            initials: artist.initials,
            color: artist.color,
          ),
        ),
  ),
);

final podcasts = List<Preference>.unmodifiable(
  podcastCatalog.map(
    (show) => (
      name: show.name,
      category: show.category,
      initials: show.initials,
      color: show.color,
    ),
  ),
);

class ListeningPreferences {
  const ListeningPreferences({
    this.artists = const {},
    this.podcasts = const {},
  });

  final Set<String> artists;
  final Set<String> podcasts;

  Set<String> forKind(PreferenceKind kind) =>
      kind == PreferenceKind.artist ? artists : podcasts;
}

final listeningPreferencesProvider =
    NotifierProvider<ListeningPreferencesController, ListeningPreferences>(
      ListeningPreferencesController.new,
    );

class ListeningPreferencesController extends Notifier<ListeningPreferences> {
  static const _key = 'sidewave.listening.v1';

  @override
  ListeningPreferences build() {
    final stored = ref.read(localStoreProvider).read(_key);
    if (stored is! Map<String, dynamic>) return const ListeningPreferences();

    Set<String> strings(Object? value) =>
        value is List ? Set.unmodifiable(value.whereType<String>()) : const {};

    return ListeningPreferences(
      artists: strings(stored['artists']),
      podcasts: strings(stored['podcasts']),
    );
  }

  void toggleArtist(String name) {
    final followed = {...state.artists};
    if (!followed.remove(name)) followed.add(name);
    save(followed, state.podcasts);
  }

  void togglePodcast(String name) {
    final shows = {...state.podcasts};
    if (!shows.remove(name)) shows.add(name);
    save(state.artists, shows);
  }

  void save(Set<String> artists, Set<String> podcasts) {
    state = ListeningPreferences(
      artists: Set.unmodifiable(artists),
      podcasts: Set.unmodifiable(podcasts),
    );
    ref.read(localStoreProvider).write(_key, {
      'artists': state.artists.toList(),
      'podcasts': state.podcasts.toList(),
    });
  }
}
