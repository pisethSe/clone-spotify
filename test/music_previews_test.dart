import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/catalog/music_catalog.dart';
import 'package:sidewave/features/home/discovery.dart';
import 'package:sidewave/features/home/home_page.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';
import 'package:sidewave/features/search/search_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final text = File('assets/catalog/music.json').readAsStringSync();
  final extra = MusicCatalog.readPreviews(text);
  final catalog = MusicCatalog.withPreviews(extra);
  final origin = Uri.https('sidewave.test');
  ProviderContainer setup() {
    final container = ProviderContainer(
      overrides: [musicProvider.overrideWithValue(catalog)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'a server-free launch keeps local music and adds 60 streaming previews',
    () {
      expect(catalog.online, isFalse);
      expect(catalog.tracks.length, 84);
      expect(catalog.tracks.map((r) => r.id).toSet().length, 84);
      expect(extra.artists.length, 12);
      expect(extra.previews.length, 60);
      expect(extra.previews.values.map((e) => e.audio).toSet().length, 60);
      expect(catalog.tracks.take(24), MusicCatalog.expanded.tracks);
      for (final r in extra.tracks) {
        final media = catalog.media[r.id]!;
        expect(media.duration.inMilliseconds, inInclusiveRange(29000, 31000));
        final preview = extra.previews[r.id]!;
        expect(preview.audio, media.audio);
        expect(preview.link.queryParameters['i'], r.id.substring(6));
        expect(preview.artwork.host, 'is1-ssl.mzstatic.com');
      }
    },
  );

  test(
    'requested artists and songs can be found including the alternate spelling',
    () {
      for (final entry in {
        'The Weekend': 11,
        'The Weeknd': 11,
        'Justin Bieber': 9,
        'Cigarettes After Sex': 9,
      }.entries) {
        final result = searchCatalog(text: entry.key, music: catalog);
        expect(result.artists.length, 1);
        expect(result.tracks.length, entry.value);
      }
      for (final song in [
        'Apocalypse',
        'Love Yourself',
        'Blinding Lights',
        'Starboy (feat. Daft Punk)',
      ]) {
        expect(
          searchCatalog(text: song, music: catalog).tracks.first.title,
          song,
        );
      }
    },
  );

  test(
    'network responses only resolve matching Apple tokens against the manifest',
    () async {
      final row = (jsonDecode(text) as List).first as Map<String, dynamic>;
      row['preview'] = 'https://invalid.example/audio.m4a';
      final client = MockClient(
        (request) async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'items': [row],
              'nextOffset': null,
            }),
          ),
          200,
        ),
      );
      final result = await MusicCatalog.fetch(client, origin);
      expect(result.online, isTrue);
      expect(result.previews.values.single, extra.previews.values.first);
      expect(
        () => MusicCatalog.readPreviews(jsonEncode([row])),
        throwsFormatException,
      );
      row['audio'] = 'apple:1';
      await expectLater(
        MusicCatalog.fetch(client, origin),
        throwsFormatException,
      );
      expect(
        () => resolveRecording(
          row['id'],
          'https://unknown.test',
          origin,
          extra.previews,
        ),
        throwsFormatException,
      );
      client.close();
    },
  );

  test('shuffle excludes hidden songs, avoids a repeat and preserves the full original order', () {
    final c = setup();
    final first = extra.tracks.first;
    c.read(hiddenRecommendationsProvider.notifier).hide(first.id);
    final picks = c.read(rotationProvider);
    expect(picks.length, 59);
    expect(picks, isNot(contains(first)));
    final ctrl = c.read(previewQueueOrderProvider.notifier);
    final orders = <String>{};
    for (var i = 1; i <= 12; i++) {
      final start = ctrl.shufflePicks(picks, current: first, random: Random(i));
      final queue = c.read(previewQueueOrderProvider);
      expect(start?.artist, isNot(first.artist));
      expect(queue.first, start);
      expect(queue.shuffled, isTrue);
      expect(queue, unorderedEquals(picks));
      expect(queue.source, 'mix:rotation');
      orders.add(queue.map((r) => r.id).join());
      for (var j = 1; j < queue.length; j++) {
        if (queue[j].artist == queue[j - 1].artist) {
          expect(
            queue.skip(j).every((r) => r.artist == queue[j].artist),
            isTrue,
          );
        }
      }
      ctrl.setShuffle(false, start!.id);
      expect(c.read(previewQueueOrderProvider), picks);
    }
    expect(orders.length, 12);
    expect(ctrl.shufflePicks([]), isNull);
    expect(ctrl.shufflePicks([first]), first);
    expect(c.read(previewQueueOrderProvider).shuffled, isFalse);
  });

  test(
    'save and playlist actions retain real songs alongside bundled tracks',
    () {
      final c = setup();
      final song = extra.tracks.first;
      c.read(savedReleasesProvider.notifier).toggle(song.id);
      expect(c.read(savedReleasesProvider), contains(song.id));
      final ctrl = c.read(playlistsProvider.notifier);
      final id = ctrl.create('Favorites')!;
      ctrl.addReleases(id, [song.id, catalog.tracks.first.id, song.id]);
      expect(
        playlistReleases(c.read(playlistsProvider).single, catalog.tracks),
        [song, catalog.tracks.first],
      );
    },
  );
}
