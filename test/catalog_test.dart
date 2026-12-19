import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/music_catalog.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/player/listening_history.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';
import 'package:sidewave/features/player/system_media.dart';

final origin = Uri.parse('https://music.example.test');
Map<String, dynamic> row(String id) => {
  'id': id,
  'title': 'Sample $id',
  'artistId': 'mare',
  'artist': 'Maré',
  'artistGenre': 'Jazz',
  'genre': 'Jazz',
  'artistMark': 'MS',
  'artistBio': 'New release',
  'artistColor': '#ffffff',
  'color': '#fedfaa',
  'albumId': 'morning',
  'album': 'Morning',
  'kind': 'EP',
  'trackNumber': 1,
  'durationMs': 6000,
  'audio': '/_cdn/static/$id.mp3',
};

void main() {
  test(
    'Search follows pagination and merges duplicates by stable ID',
    () async {
      final offsets = <String?>[];
      final client = MockClient((r) async {
        expect(r.url.path, '/_api/catalog');
        expect(r.url.queryParameters['q'], 'Maré');
        offsets.add(r.url.queryParameters['offset']);
        final first = offsets.length == 1;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'nextOffset': first ? 1 : null,
              'items': [row('one'), if (!first) row('two')],
            }),
          ),
          200,
        );
      });
      final music = await MusicCatalog.fetch(client, origin, query: 'Maré');
      expect(offsets, ['0', '1']);
      expect(music.online, isTrue);
      expect(music.tracks.map((t) => t.id), ['one', 'two']);
      expect(music.artists.single.name, 'Maré');
      expect(music.media['two']!.album, 'Morning');
      expect(music.media['one']!.audio, origin.resolve('/_cdn/static/one.mp3'));
    },
  );

  test(
    'A repeated cursor fails and an empty server catalog stays empty',
    () async {
      final client = MockClient(
        (_) async => http.Response('{"items":[],"nextOffset":0}', 200),
      );
      await expectLater(
        MusicCatalog.fetch(client, origin),
        throwsFormatException,
      );
      final music = MusicCatalog.fromRows([], origin);
      expect(music.tracks, isEmpty);
      expect(music.online, isTrue);
    },
  );

  test('An external media URL is rejected', () {
    expect(
      () => MusicCatalog.fromRows([
        {...row('one'), 'audio': 'https://other.example.test/a.mp3'},
      ], origin),
      throwsFormatException,
    );
  });

  final music = MusicCatalog.fromRows([
    row('one'),
    row('two'),
    row('three'),
  ], origin);
  ProviderContainer scope(AccountStore store, {SystemMedia? media}) =>
      ProviderContainer.test(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          musicProvider.overrideWithValue(music),
          systemMediaProvider.overrideWithValue(media),
        ],
      );
  test(
    'Recover a paused account, seek before playback, reorder and dismiss',
    () async {
      final store = AccountStore(
        {
          'queueOrder': ['two', 'removed', 'one', 'one'],
          'playback': {'releaseId': 'two', 'positionMs': 1480},
        },
        'River',
        () {},
      );
      final c = scope(store);
      final player = c.read(previewPlayerProvider.notifier);
      expect(c.read(previewPlayerProvider)?.status, PreviewStatus.paused);
      expect(player.position.inMilliseconds, 1480);
      expect(player.duration?.inSeconds, 6);
      expect(c.read(previewQueueOrderProvider).map((t) => t.id), [
        'two',
        'one',
        'three',
      ]);
      await player.seek(const Duration(milliseconds: 2300));
      expect(store.document()['playback'], {
        'releaseId': 'two',
        'positionMs': 2300,
      });
      c
          .read(previewQueueOrderProvider.notifier)
          .save(music.tracks.reversed.toList());
      expect(store.document()['queueOrder'], ['three', 'two', 'one']);
      await player.dismiss();
      expect(store.document()['playback'], isNull);
      expect(c.read(previewPlayerProvider), isNull);
    },
  );

  test('A playlist keeps unavailable entries while visible tracks change', () {
    final store = AccountStore(
      {
        'playlists': [
          <String, dynamic>{
            'id': 'mix',
            'name': 'Morning',
            'releaseIds': ['one', 'absent', 'two'],
          },
        ],
      },
      'River',
      () {},
    );
    final c = scope(store);
    final playlist = c.read(playlistsProvider).single;
    final visible = playlistReleases(playlist, music.tracks);
    expect(visible.map((t) => t.id), ['one', 'two']);
    final editor = c.read(playlistsProvider.notifier);
    editor.edit('mix', 'Evening', [visible.last]);
    editor.addReleases('mix', ['three', 'unknown']);
    expect(store.document()['playlists'], [
      {
        'id': 'mix',
        'name': 'Evening',
        'releaseIds': ['two', 'absent', 'three'],
      },
    ]);
  });

  test('History follows the server limit as more tracks are added', () {
    final store = AccountStore({}, 'River', () {});
    final c = scope(store);
    final history = c.read(listeningHistoryProvider.notifier);
    for (int i = 0; i < 102; i++) {
      history.record('song-$i');
    }
    history.record('song-4');
    final saved = store.document()['history'] as List;
    expect(saved.length, 100);
    expect(saved.first['releaseId'], 'song-4');
    expect(saved.last['releaseId'], 'song-2');
  });

  test('Withdrawn media does not start, and completed progress resets', () {
    ProviderContainer resume(String id) => scope(
      AccountStore(
        {
          'playback': {'releaseId': id, 'positionMs': 9250},
        },
        'River',
        () {},
      ),
    );
    expect(resume('deleted').read(previewPlayerProvider), isNull);
    final c = resume('one');
    expect(c.read(previewPlayerProvider)?.status, PreviewStatus.paused);
    expect(c.read(previewPlayerProvider.notifier).position, Duration.zero);
  });

  test(
    'System seek and stop update the active queue, metadata and library',
    () async {
      final store = AccountStore(
        {
          'playback': {'releaseId': 'two', 'positionMs': 1600},
        },
        'River',
        () {},
      );
      final media = SystemMedia();
      final c = scope(store, media: media);
      c.read(previewPlayerProvider);
      await media.seek(const Duration(seconds: 3));
      expect(media.queue.value.map((item) => item.id), ['one', 'two', 'three']);
      expect(media.mediaItem.value?.album, 'Morning');
      expect(media.playbackState.value.queueIndex, 1);
      expect(media.playbackState.value.updatePosition.inSeconds, 3);
      expect(media.playbackState.value.playing, isFalse);
      await media.stop();
      expect(media.queue.value, isEmpty);
      expect(media.mediaItem.value, isNull);
      expect(store.document()['playback'], isNull);
    },
  );
}
