import '../../core/widgets/filter_field.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../library/playlists.dart';
import '../podcasts/podcast_catalog.dart';

String normalizeQuery(String text) =>
    searchKey(text).replaceAll(RegExp(r'\s+'), ' ');

enum Mood {
  focus('Focus', ['Ambient', 'Jazz', 'Electronic']),
  unwind('Unwind', ['R&B', 'Dream pop', 'Indie folk', 'Ambient']),
  energy('Energy', ['Alt rock', 'Hip-hop', 'Electronic']),
  lateNight('Late night', ['Jazz', 'R&B', 'Hip-hop', 'Dream pop']);

  const Mood(this.label, this.genres);
  final String label;
  final List<String> genres;
  List<Release> tracks(Iterable<Release> music) => [
    for (final genre in genres)
      ...music.where((r) => searchKey(r.genre) == searchKey(genre)),
  ];
}

typedef AlbumHit = ({
  String id,
  String title,
  String kind,
  List<Release> tracks,
});
List<AlbumHit> albumsIn(MusicCatalog music) {
  final groups = <String, List<Release>>{};
  for (final r in music.tracks) {
    final id = music.media[r.id]?.albumId ?? r.id;
    (groups[id] ??= []).add(r);
  }
  return [
    for (final e in groups.entries)
      () {
        final rows = e.value
          ..sort(
            (a, b) => (music.media[a.id]?.trackNumber ?? 1).compareTo(
              music.media[b.id]?.trackNumber ?? 1,
            ),
          );
        final info = music.media[rows.first.id];
        return (
          id: e.key,
          title: info?.album ?? rows.first.title,
          kind: info?.kind ?? 'Single',
          tracks: rows,
        );
      }(),
  ];
}

class SearchResults {
  SearchResults({
    required this.tracks,
    required this.artists,
    required this.albums,
    required this.playlists,
    required this.shows,
    required this.episodes,
    required this.suggestions,
  });
  final List<Release> tracks;
  final List<Artist> artists;
  final List<AlbumHit> albums;
  final List<Playlist> playlists;
  final List<PodcastShow> shows;
  final List<PodcastEntry> episodes;
  final List<String> suggestions;
  Map<String, int> get counts => {
    'Artists': artists.length,
    'Tracks': tracks.length,
    'Albums': albums.length,
    'Playlists': playlists.length,
    'Podcasts': shows.length,
    'Episodes': episodes.length,
  };
  // Single-track releases have their own Albums filter, but appear only once
  // on All when the track and the album have the same title.
  Iterable<AlbumHit> get distinctAlbums => albums.where(
    (a) =>
        a.tracks.length != 1 ||
        a.title != a.tracks.first.title ||
        !tracks.contains(a.tracks.first),
  );
  int get total =>
      tracks.length +
      artists.length +
      distinctAlbums.length +
      playlists.length +
      shows.length +
      episodes.length;
}

// Exact matches always win. A listener's preferences break ties between
// equally relevant results, without suppressing an explicitly searched title.
SearchResults searchCatalog({
  required String text,
  required MusicCatalog music,
  List<Playlist> library = const [],
  List<Release> preferred = const [],
  List<String> recent = const [],
  Set<String>? visibleIds,
}) {
  final query = normalizeQuery(text)
      .replaceAll(RegExp(r'\bthe weekend\b'), 'the weeknd');
  final terms = query.split(' ').toSet();
  final priority = {for (final (i, r) in preferred.indexed) r.id: i};
  final artistRank = <String, int>{};
  for (final (i, r) in preferred.indexed) {
    artistRank.putIfAbsent(r.artist, () => i);
  }
  bool matches(String text) {
    final key = normalizeQuery(text);
    return terms.every(key.contains);
  }

  int score(String name) {
    final key = normalizeQuery(name);
    if (key == query) return 0;
    if (key.startsWith(query)) return 1;
    if (key.split(' ').any((s) => s.startsWith(query))) return 2;
    if (key.contains(query)) return 3;
    return 4;
  }

  List<T> ranked<T>(
    Iterable<T> hits,
    String Function(T) label, [
    int? Function(T)? priorityOf,
  ]) {
    final list = [
      for (final (i, x) in hits.indexed)
        (
          hit: x,
          rank: score(label(x)),
          preference: priorityOf?.call(x) ?? preferred.length,
          index: i,
        ),
    ];
    list.sort((a, b) {
      if (a.rank != b.rank) return a.rank.compareTo(b.rank);
      if (a.preference != b.preference) {
        return a.preference.compareTo(b.preference);
      }
      return a.index.compareTo(b.index);
    });
    return list.map((x) => x.hit).toList();
  }

  if (query.isEmpty) {
    return SearchResults(
      tracks: music.tracks,
      artists: [],
      albums: [],
      playlists: [],
      shows: [],
      episodes: [],
      suggestions: [],
    );
  }
  final tracks = ranked(
    music.tracks.where(
      (r) =>
          visibleIds?.contains(r.id) ??
          matches(
            '${r.title} ${r.artist} ${r.genre} ${music.media[r.id]?.album ?? ""}',
          ),
    ),
    (r) => r.title,
    (r) => priority[r.id],
  );
  final artists = ranked(
    music.artists.where((a) => matches(a.name)),
    (a) => a.name,
    (a) => artistRank[a.name],
  );
  final albums = ranked(
    albumsIn(music).where(
      (a) =>
          matches('${a.title} ${a.tracks.first.artist}') &&
          (visibleIds == null ||
              a.tracks.any((r) => visibleIds.contains(r.id))),
    ),
    (a) => a.title,
    (a) => priority[a.tracks.first.id],
  );
  final playlists = ranked(
    library.where((p) => matches(p.name)),
    (p) => p.name,
  );
  final shows = ranked(
    podcastCatalog.where((s) => matches('${s.name} ${s.host} ${s.category}')),
    (s) => s.name,
  );
  final episodes = <PodcastEntry>[
    for (final s in podcastCatalog)
      for (final e in s.episodes)
        if (matches('${s.name} ${s.host} ${e.title} ${e.notes}'))
          (show: s, episode: e),
  ]..sort((a, b) => b.episode.date.compareTo(a.episode.date));
  final options = <String, String>{};
  void offer(String term) {
    final key = normalizeQuery(term);
    if (key != query && key.isNotEmpty && key.contains(query)) {
      options.putIfAbsent(key, () => term);
    }
  }

  for (final item in recent) {
    offer(item);
  }
  for (final a in artists) {
    offer(a.name);
  }
  for (final r in tracks) {
    offer(r.title);
    offer(r.genre);
  }
  for (final a in albums) {
    offer(a.title);
  }
  for (final p in playlists) {
    offer(p.name);
  }
  for (final s in shows) {
    offer(s.name);
    offer(s.host);
  }
  for (final e in episodes) {
    offer(e.episode.title);
  }
  return SearchResults(
    tracks: tracks,
    artists: artists,
    albums: albums,
    playlists: playlists,
    shows: shows,
    episodes: episodes,
    suggestions: ranked(options.values, (s) => s).take(5).toList(),
  );
}
