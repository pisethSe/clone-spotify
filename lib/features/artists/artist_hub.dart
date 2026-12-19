import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/storage/local_store.dart';
import '../account/api.dart';
import '../catalog/album_data.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../home/discovery.dart';
import '../onboarding/listening_preferences.dart';
import '../player/listening_history.dart';
import '../search/search_engine.dart';

const sizes = ['XS', 'S', 'M', 'L', 'XL', '2XL'];
const alertsPath = '/home/release-alerts';

class ArtistPrefs {
  const ArtistPrefs({
    this.alerts = const {},
    this.read = const {},
    this.wishlist = const {},
    this.contribute = false,
  });
  final Set<String> alerts, read;
  final Map<String, String> wishlist;
  final bool contribute;
  factory ArtistPrefs.from(Object? data) {
    if (data is! Map) return const ArtistPrefs();
    Set<String> ids(String key, int max) => data[key] is List
        ? (data[key] as List).whereType<String>().take(max).toSet()
        : {};
    final w = data['wishlist'];
    return ArtistPrefs(
      alerts: ids('alerts', 100),
      read: ids('read', 500),
      contribute: data['contribute'] == true,
      wishlist: {
        if (w is Map)
          for (final e in w.entries.take(100))
            if (e.key is String &&
                (sizes.contains(e.value) || e.value == 'one'))
              e.key as String: e.value as String,
      },
    );
  }
  Map<String, Object> get json => {
    'alerts': alerts.toList(),
    'read': read.toList(),
    'wishlist': wishlist,
    'contribute': contribute,
  };
}

final artistPrefsProvider = NotifierProvider<ArtistSettings, ArtistPrefs>(
  ArtistSettings.new,
);

class ArtistSettings extends Notifier<ArtistPrefs> {
  static const key = 'sidewave.artistPrefs.v1';
  @override
  ArtistPrefs build() {
    ref.listen(listeningPreferencesProvider.select((p) => p.artists), (
      before,
      after,
    ) {
      final removed = ref
          .read(musicProvider)
          .artists
          .where(
            (a) => before?.contains(a.name) == true && !after.contains(a.name),
          )
          .map((a) => a.id);
      final next = {...state.alerts}..removeAll(removed);
      if (next.length != state.alerts.length) _set(alerts: next);
    });
    return ArtistPrefs.from(ref.watch(localStoreProvider).read(key));
  }

  void _set({
    Set<String>? alerts,
    Set<String>? read,
    Map<String, String>? wishlist,
    bool? contribute,
  }) {
    state = ArtistPrefs(
      alerts: alerts ?? state.alerts,
      read: read ?? state.read,
      wishlist: wishlist ?? state.wishlist,
      contribute: contribute ?? state.contribute,
    );
    ref.read(localStoreProvider).write(key, state.json);
  }

  void bell(Artist a) {
    final alerts = {...state.alerts};
    if (!ref.read(listeningPreferencesProvider).artists.contains(a.name)) {
      ref.read(listeningPreferencesProvider.notifier).toggleArtist(a.name);
      alerts.add(a.id);
    } else if (!alerts.remove(a.id)) {
      alerts.add(a.id);
    }
    _set(alerts: alerts.take(100).toSet());
  }

  void mark(Iterable<String> ids) =>
      _set(read: {...ids, ...state.read}.take(500).toSet());
  void contribute(bool enabled) => _set(contribute: enabled);
  void wish(String id, String? size) {
    final w = {...state.wishlist}..remove(id);
    if (size != null && (sizes.contains(size) || size == 'one')) w[id] = size;
    if (w.length <= 100) _set(wishlist: w);
  }
}

typedef ReleaseNews = ({Artist artist, AlbumHit album, String date});
final releaseNewsProvider = Provider<List<ReleaseNews>>((ref) {
  final prefs = ref.watch(artistPrefsProvider);
  final following = ref.watch(listeningPreferencesProvider).artists;
  final music = ref.watch(musicProvider);
  final artists = {
    for (final a in music.artists)
      if (prefs.alerts.contains(a.id) && following.contains(a.name)) a.name: a,
  };
  final published = albumsIn(music);
  return [
    for (final hit in published)
      if (artists[hit.tracks.first.artist] case final Artist a)
        (artist: a, album: hit, date: music.dates[hit.id] ?? ''),
  ]..sort((a, b) => b.date.compareTo(a.date));
});
final unreadReleasesProvider = Provider<int>((ref) {
  final seen = ref.watch(artistPrefsProvider).read;
  return ref
      .watch(releaseNewsProvider)
      .where((r) => !seen.contains(r.album.id))
      .length;
});

typedef Audience = ({int listeners, int plays, Map<String, int> tracks});
final audienceProvider = FutureProvider.autoDispose.family<Audience?, String>((
  ref,
  id,
) async {
  if (!ref.watch(musicProvider).online) return null;
  final client = http.Client();
  ref.onDispose(client.close);
  final r = await client
      .get(
        apiOrigin()
            .resolve('/_api/catalog/audience')
            .replace(queryParameters: {'artist': id}),
      )
      .timeout(const Duration(seconds: 6));
  if (r.statusCode != 200) throw const FormatException('No audience data');
  final result = jsonDecode(r.body)['summary'];
  if (result == null) return null;
  return (
    listeners: result['listeners'] as int,
    plays: result['plays'] as int,
    tracks: {
      for (final t in result['tracks']) t['id'] as String: t['plays'] as int,
    },
  );
});

class ArtistHub {
  ArtistHub(
    this.artist,
    this.music,
    List<ListeningEntry> events,
    DateTime today, {
    this.audience,
  }) {
    tracks = music.tracks.where((t) => t.artist == artist.name).toList();
    albums =
        albumsIn(music)
            .where((h) => h.tracks.first.artist == artist.name)
            .toList()
          ..sort(
            (a, b) =>
                (music.dates[b.id] ?? '').compareTo(music.dates[a.id] ?? ''),
          );
    final matches = albumData.where((b) => b['id'] == artist.id).firstOrNull;
    playlistTitle = matches?['list'] as String? ?? 'Artist picks';
    final map = {for (final r in music.tracks) r.id: r};
    final picks = (matches?['picks'] as List?) ?? [];
    playlist = [
      for (final id in picks)
        if (map[id] case final Release t) t,
    ];
    final ids = tracks.map((t) => t.id).toSet();
    final seen = <ListeningEntry>{};
    DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    for (final e in events) {
      final days = day(today).difference(day(e.playedAt)).inDays;
      if (!ids.contains(e.releaseId) ||
          days < 0 ||
          days >= 28 ||
          !seen.add(e)) {
        continue;
      }
      weeks[3 - days ~/ 7]++;
      plays.update(e.releaseId, (n) => n + 1, ifAbsent: () => 1);
    }
    final scores = audience?.tracks.isNotEmpty == true
        ? audience!.tracks
        : plays;
    final order = tracks.map((t) => t.id).toList();
    ranked = [...tracks]
      ..sort((a, b) {
        final delta = (scores[b.id] ?? 0).compareTo(scores[a.id] ?? 0);
        return delta != 0
            ? delta
            : order.indexOf(a.id).compareTo(order.indexOf(b.id));
      });
  }
  final Artist artist;
  final MusicCatalog music;
  final Audience? audience;
  late final List<Release> tracks, playlist, ranked;
  late final String playlistTitle;
  late final List<AlbumHit> albums;
  final weeks = List<int>.filled(4, 0);
  final plays = <String, int>{};
  int get total => weeks.reduce((a, b) => a + b);
  bool get hasPreviews => tracks.any((r) => music.previews.containsKey(r.id));
  bool get verified => music.verified.contains(artist.id);
  String get base => '/home/artist/${artist.id}';
  String get rankingLabel => audience?.tracks.isNotEmpty == true
      ? 'Popular · Last 28 days'
      : total > 0
      ? 'Your most played'
      : 'Artist picks';
}

final artistHubProvider = Provider.autoDispose.family<ArtistHub?, String>((
  ref,
  id,
) {
  final music = ref.watch(musicProvider);
  final artist = music.artists.where((a) => a.id == id).firstOrNull;
  if (artist == null) return null;
  return ArtistHub(
    artist,
    music,
    ref.watch(playLogProvider),
    ref.watch(localDayProvider),
    audience: ref.watch(audienceProvider(id)).asData?.value,
  );
});
