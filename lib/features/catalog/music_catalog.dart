import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../account/api.dart';
import 'artist_catalog.dart';
import 'album_data.dart';
import 'catalog.dart';

typedef ApplePreview = ({Uri audio, Uri artwork, Uri link});

/// Only the bundled manifest supplies external destinations. Catalog and
/// listening-room responses carry a token, never an arbitrary streaming URL.
Uri resolveRecording(
  String id,
  String token,
  Uri origin,
  Map<String, ApplePreview> previews,
) {
  if (RegExp(r'^/_cdn/static/[a-zA-Z0-9_-]+\.mp3$').hasMatch(token)) {
    return origin.resolve(token);
  }
  final item = previews[id];
  if (item != null &&
      id == token.replaceFirst('apple:', 'apple-') &&
      token.startsWith('apple:')) {
    return item.audio;
  }
  throw const FormatException('Unexpected audio URL');
}

ApplePreview _preview(Json row) {
  Uri checked(String key, String host) {
    final uri = Uri.parse(row[key] as String);
    if (uri.scheme != 'https' ||
        uri.host != host ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort) {
      throw FormatException('Invalid $key location');
    }
    return uri;
  }

  final link = checked('link', 'music.apple.com');
  final key = link.queryParameters['i'];
  if (key == null ||
      !RegExp(r'^[0-9]+$').hasMatch(key) ||
      row['id'] != 'apple-$key' ||
      row['audio'] != 'apple:$key') {
    throw const FormatException('Mismatched preview ID');
  }
  return (
    audio: checked('preview', 'audio-ssl.itunes.apple.com'),
    artwork: checked('artwork', 'is1-ssl.mzstatic.com'),
    link: link,
  );
}

typedef TrackMedia = ({
  Uri audio,
  String albumId,
  String album,
  String kind,
  Duration duration,
  int trackNumber,
});

/// A snapshot is replaced as a whole. Queue entries and playlist rows share
/// the same IDs and order, even when a search response arrives later.
class MusicCatalog {
  const MusicCatalog(
    this.tracks,
    this.artists,
    this.media, {
    this.online = false,
    this.previews = const {},
    this.verified = const {},
    this.dates = const {},
  });
  static const bundled = MusicCatalog(catalog, artistCatalog, {});
  final List<Release> tracks;
  final List<Artist> artists;
  final Map<String, TrackMedia> media;
  final bool online;
  final Map<String, ApplePreview> previews;
  final Set<String> verified;
  final Map<String, String> dates;
  static final expanded = _offline();
  static MusicCatalog _offline() {
    final entries = [...catalog];
    final info = <String, TrackMedia>{};
    final dates = <String, String>{};
    final verified = <String>{};
    for (final row in albumData) {
      final id = row['id'] as String;
      final artist = artistCatalog.firstWhere((a) => a.id == id);
      final album = row['album'] as String;
      if (row['verified'] == true) verified.add(id);
      dates[album] = row['date'] as String;
      dates[row['single'] as String] = row['earlier'] as String;
      for (final (index, t) in (row['tracks'] as List).indexed) {
        final key = t['id'] as String;
        entries.add((
          id: key,
          title: t['title'] as String,
          artist: artist.name,
          genre: artist.genre,
          color: Color(
            int.parse('ff${(row['color'] as String).substring(1)}', radix: 16),
          ),
        ));
        info[key] = (
          audio: Uri.parse('asset:assets/previews/$key.mp3'),
          albumId: album,
          album: row['title'] as String,
          kind: 'Album',
          duration: Duration(milliseconds: t['ms']),
          trackNumber: index + 1,
        );
      }
    }
    return MusicCatalog(
      List.unmodifiable(entries),
      artistCatalog,
      Map.unmodifiable(info),
      verified: Set.unmodifiable(verified),
      dates: Map.unmodifiable(dates),
    );
  }

  static MusicCatalog fromRows(
    List<Json> rows,
    Uri origin, {
    Map<String, ApplePreview> sources = const {},
    bool online = true,
  }) {
    final previews = <String, ApplePreview>{};
    final verified = <String>{};
    final dates = <String, String>{};
    final tracks = <Release>[];
    final artists = <String, Artist>{};
    final metadata = <String, TrackMedia>{};
    Color color(String hex) =>
        Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
    for (final row in rows) {
      final id = row['id'] as String;
      final artistId = row['artistId'] as String;
      final name = row['artist'] as String;
      final path = row['audio'] as String;
      final uri = resolveRecording(id, path, origin, sources);
      if (metadata.containsKey(id)) continue;
      if (path.startsWith('apple:')) previews[id] = sources[id]!;
      if (row['verified'] == true) verified.add(artistId);
      if (row['releasedOn'] case final String day) {
        dates[row['albumId'] as String] = day;
      }
      tracks.add((
        id: id,
        title: row['title'] as String,
        artist: name,
        genre: row['genre'] as String,
        color: color(row['color']),
      ));
      artists[artistId] = (
        id: artistId,
        name: name,
        initials: row['artistMark'] as String,
        genre: row['artistGenre'] as String,
        bio: row['artistBio'] as String,
        color: color(row['artistColor']),
      );
      metadata[id] = (
        audio: uri,
        albumId: row['albumId'] as String,
        album: row['album'] as String,
        kind: row['kind'] as String,
        trackNumber: row['trackNumber'] as int,
        duration: Duration(milliseconds: row['durationMs'] as int),
      );
    }
    return MusicCatalog(
      List.unmodifiable(tracks),
      List.unmodifiable(artists.values),
      Map.unmodifiable(metadata),
      online: online,
      previews: Map.unmodifiable(previews),
      verified: Set.unmodifiable(verified),
      dates: Map.unmodifiable(dates),
    );
  }

  static MusicCatalog readPreviews(String manifest) {
    final rows = (jsonDecode(manifest) as List).cast<Json>();
    return fromRows(
      rows,
      Uri(),
      online: false,
      sources: {for (final row in rows) row['id'] as String: _preview(row)},
    );
  }

  static final _manifest = rootBundle
      .loadString('assets/catalog/music.json')
      .then(readPreviews);

  // Without a Sidewave server the original tracks still play locally.
  // Apple's previews always stream directly and require connectivity.
  static MusicCatalog withPreviews(MusicCatalog extra) => MusicCatalog(
    List.unmodifiable([...expanded.tracks, ...extra.tracks]),
    List.unmodifiable([...expanded.artists, ...extra.artists]),
    Map.unmodifiable({...expanded.media, ...extra.media}),
    verified: expanded.verified,
    dates: expanded.dates,
    previews: extra.previews,
  );

  static Future<MusicCatalog> fetch(
    http.Client client,
    Uri origin, {
    String query = '',
  }) async {
    final rows = <Json>[];
    int? offset = 0;
    while (offset != null) {
      final url = origin
          .resolve('/_api/catalog')
          .replace(
            queryParameters: {
              'limit': '50',
              'offset': '$offset',
              if (query.isNotEmpty) 'q': query,
            },
          );
      final response = await client
          .get(url)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw ApiFailure(response.statusCode, 'Catalog unavailable');
      }
      final page = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      rows.addAll((page['items'] as List).cast<Json>());
      final next = page['nextOffset'] as int?;
      if (next != null && next <= offset) {
        throw const FormatException('Invalid catalog page');
      }
      offset = next;
    }
    if (!rows.any((r) => r['audio'].toString().startsWith('apple:'))) {
      return fromRows(rows, origin);
    }
    final sources = (await _manifest).previews;
    // A newer server may advertise songs not shipped in this app version.
    rows.removeWhere(
      (r) =>
          r['audio'].toString().startsWith('apple:') &&
          !sources.containsKey(r['id']),
    );
    return fromRows(rows, origin, sources: sources);
  }

  static Future<MusicCatalog> load() async {
    final client = http.Client();
    try {
      return await fetch(
        client,
        apiOrigin(),
      ).timeout(const Duration(seconds: 5));
    } catch (_) {
      try {
        return withPreviews(await _manifest);
      } catch (_) {
        return expanded;
      }
    } finally {
      client.close();
    }
  }
}

final musicProvider = Provider<MusicCatalog>((_) => MusicCatalog.bundled);

final searchMusicProvider = FutureProvider.autoDispose
    .family<Set<String>, String>((ref, q) async {
      final client = http.Client();
      ref.onDispose(client.close);
      await Future<void>.delayed(const Duration(milliseconds: 240));
      if (!ref.mounted) return {};
      final result = await MusicCatalog.fetch(client, apiOrigin(), query: q);
      return result.tracks.map((r) => r.id).toSet();
    });
