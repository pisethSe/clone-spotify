import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';
import 'package:sidewave/features/player/system_media.dart';

class _Transport extends PreviewPlayer {
  @override
  AudioPreview? build() => null;
  @override
  Future<void> start(Release track) async {
    state = (release: track, status: PreviewStatus.playing);
  }

  @override
  Future<void> pause() async {
    state = (release: state!.release, status: PreviewStatus.paused);
  }
}

void main() {
  final tracks = [catalog[2], catalog[0], catalog[4]];
  ProviderContainer scope(
    LocalStore store, {
    SystemMedia? media,
    bool simulated = false,
  }) => ProviderContainer.test(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      systemMediaProvider.overrideWithValue(media),
      if (simulated) previewPlayerProvider.overrideWith(_Transport.new),
    ],
  );
  void select(PreviewQueueOrder editor) =>
      editor.select(tracks, source: 'playlist:demo', title: 'After hours');
  test(
    'Pausing a selected playlist keeps a manually edited queue intact',
    () async {
      final c = scope(AccountStore({}, 'River', () {}), simulated: true);
      final player = c.read(previewPlayerProvider.notifier);
      final changed = tracks.reversed.toList();
      await player.playFrom(
        tracks[1],
        tracks,
        source: 'playlist:demo',
        title: 'After hours',
      );
      c.read(previewQueueOrderProvider.notifier).save(changed);
      await player.playFrom(
        tracks[1],
        tracks,
        source: 'playlist:demo',
        title: 'After hours',
      );
      expect(c.read(previewPlayerProvider)?.status, PreviewStatus.paused);
      expect(c.read(previewQueueOrderProvider), orderedEquals(changed));
    },
  );
  test(
    'A playlist owns its order, skips end and does not leak to the next track',
    () async {
      final c = scope(AccountStore({}, 'River', () {}), simulated: true);
      final player = c.read(previewPlayerProvider.notifier);
      await player.playFrom(
        tracks[1],
        tracks,
        source: 'playlist:demo',
        title: 'After hours',
      );
      expect(c.read(previewQueueOrderProvider), orderedEquals(tracks));
      await player.skip(1);
      expect(c.read(previewPlayerProvider)?.release, tracks.last);
      await player.skip(1);
      expect(c.read(previewPlayerProvider)?.release, tracks.last);
      await player.playFrom(
        tracks.last,
        tracks,
        source: 'playlist:demo',
        title: 'After hours',
      );
      expect(c.read(previewPlayerProvider)?.status, PreviewStatus.paused);
      await player.skip(-1);
      expect(c.read(previewPlayerProvider)?.release, tracks[1]);
      player.setRepeat(QueueRepeat.all);
      await player.skip(1);
      await player.skip(1);
      expect(c.read(previewPlayerProvider)?.release, tracks.first);
    },
  );
  test(
    'Repeat one applies to completion, repeat all wraps both directions',
    () {
      final order = PlaybackQueue(tracks);
      expect(order.destination(tracks.last.id, 1, automatic: true), isNull);
      final one = PlaybackQueue(tracks, repeat: QueueRepeat.one);
      expect(
        one.destination(tracks.first.id, 1, automatic: true),
        tracks.first,
      );
      expect(one.destination(tracks.first.id, 1), tracks[1]);
      final all = PlaybackQueue(tracks, repeat: QueueRepeat.all);
      expect(all.destination(tracks.last.id, 1, automatic: true), tracks.first);
      expect(all.destination(tracks.first.id, -1), tracks.last);
      expect(all.destination('withdrawn', 1), isNull);
      final single = PlaybackQueue([tracks.first], repeat: QueueRepeat.all);
      expect(
        single.destination(tracks.first.id, 1, automatic: true),
        tracks.first,
      );
      expect(single.destination(tracks.first.id, 1), isNull);
    },
  );
  test(
    'Shuffle keeps the current track first and round-trips across accounts',
    () {
      final store = AccountStore({}, 'River', () {});
      final c = scope(store);
      final editor = c.read(previewQueueOrderProvider.notifier);
      select(editor);
      editor.setShuffle(true, tracks[1].id, random: Random(5));
      editor.setRepeat(QueueRepeat.one);
      final order = c.read(previewQueueOrderProvider);
      expect(order, unorderedEquals(tracks));
      expect(order.first, tracks[1]);
      expect(order.shuffled, isTrue);
      final device = scope(AccountStore(store.document(), 'River', () {}));
      final restored = device.read(previewQueueOrderProvider);
      expect(restored, orderedEquals(order));
      expect(restored.title, 'After hours');
      expect(restored.repeat, QueueRepeat.one);
      device
          .read(previewQueueOrderProvider.notifier)
          .setShuffle(false, tracks[1].id);
      expect(device.read(previewQueueOrderProvider), orderedEquals(tracks));
      final other = scope(AccountStore({}, 'Other', () {}));
      expect(other.read(previewQueueOrderProvider).repeat, QueueRepeat.off);
      expect(other.read(previewQueueOrderProvider), orderedEquals(catalog));
    },
  );
  test(
    'Guest preferences survive cold starts without expanding a playlist',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = LocalStore(prefs);
      final c = scope(store);
      final editor = c.read(previewQueueOrderProvider.notifier);
      select(editor);
      editor.setRepeat(QueueRepeat.all);
      await store.flush();
      final reopened = scope(LocalStore(prefs)).read(previewQueueOrderProvider);
      expect(reopened, orderedEquals(tracks));
      expect(reopened.repeat, QueueRepeat.all);
      expect(reopened.source, 'playlist:demo');
    },
  );
  test('Play next, append and remove keep both shuffled orders unique', () {
    final c = scope(AccountStore({}, 'Listener', () {}));
    final editor = c.read(previewQueueOrderProvider.notifier);
    select(editor);
    final current = tracks.first.id;
    editor.setShuffle(true, current, random: Random(1));
    expect(editor.enqueue(tracks.first, current: current, next: true), isFalse);
    expect(editor.enqueue(catalog[5], current: current, next: true), isTrue);
    expect(c.read(previewQueueOrderProvider)[1], catalog[5]);
    expect(editor.enqueue(catalog[5], current: current, next: false), isTrue);
    expect(c.read(previewQueueOrderProvider).last, catalog[5]);
    expect(editor.remove(current, current: current), isFalse);
    expect(editor.remove(tracks[1].id, current: current), isTrue);
    editor.setShuffle(false, current);
    expect(c.read(previewQueueOrderProvider), [
      tracks.first,
      tracks.last,
      catalog[5],
    ]);
    editor.useCatalog();
    expect(c.read(previewQueueOrderProvider), orderedEquals(catalog));
  });
  test(
    'Queueing from stopped starts a fresh queue and guards the last item',
    () {
      final c = scope(AccountStore({}, 'River', () {}));
      final editor = c.read(previewQueueOrderProvider.notifier);
      editor.enqueue(tracks[0], current: null, next: false);
      expect(editor.remove(tracks[0].id, current: null), isFalse);
      editor.enqueue(tracks[1], current: null, next: true);
      expect(c.read(previewQueueOrderProvider), [tracks[1], tracks[0]]);
      editor.save([tracks.first]);
      expect(c.read(previewQueueOrderProvider), hasLength(2));
    },
  );
  test('Missing media is discarded without replaying the whole catalog', () {
    final c = scope(
      AccountStore(
        {
          'queueOrder': ['withdrawn', tracks.last.id, tracks.last.id],
          'queueSettings': {
            'source': 'playlist:demo',
            'title': 'Archived',
            'repeat': 'off',
            'original': ['withdrawn', tracks.last.id],
          },
          'playback': {'releaseId': tracks[1].id, 'positionMs': 1000},
        },
        'River',
        () {},
      ),
    );
    expect(c.read(previewQueueOrderProvider), [tracks.last]);
    expect(c.read(previewQueueOrderProvider).shuffled, isFalse);
    expect(c.read(previewPlayerProvider), isNull);
  });
  test(
    'System commands publish queue, repeat and shuffle in the active scope',
    () async {
      final media = SystemMedia();
      final c = scope(
        AccountStore(
          {
            'playback': {'releaseId': tracks.first.id, 'positionMs': 20},
          },
          'River',
          () {},
        ),
        media: media,
      );
      c.read(previewPlayerProvider);
      select(c.read(previewQueueOrderProvider.notifier));
      await media.setRepeatMode(AudioServiceRepeatMode.all);
      await media.setShuffleMode(AudioServiceShuffleMode.all);
      expect(media.playbackState.value.repeatMode, AudioServiceRepeatMode.all);
      expect(
        media.playbackState.value.shuffleMode,
        AudioServiceShuffleMode.all,
      );
      expect(
        media.playbackState.value.controls,
        contains(MediaControl.skipToPrevious),
      );
      expect(media.queue.value.first.id, tracks.first.id);
      await media.setShuffleMode(AudioServiceShuffleMode.none);
      await media.setRepeatMode(AudioServiceRepeatMode.one);
      expect(c.read(previewQueueOrderProvider).repeat, QueueRepeat.one);
      expect(media.queue.value.map((s) => s.id), tracks.map((s) => s.id));
      expect(
        media.playbackState.value.controls,
        isNot(contains(MediaControl.skipToPrevious)),
      );
    },
  );
}
