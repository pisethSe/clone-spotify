import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/player/listening_pages.dart';
import 'package:sidewave/features/player/listening_history.dart';
import 'package:sidewave/features/player/sound.dart';
import 'package:sidewave/features/player/sleep_timer.dart';
import 'package:sidewave/features/player/system_media.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText;

class _Commands implements PlaybackCommands {
  final events = <String>[];
  @override
  Future<void> resume() async {
    events.add('play');
  }

  @override
  Future<void> pause() async {
    events.add('pause');
  }

  @override
  Future<void> skip(int delta) async {
    events.add('skip $delta');
  }

  @override
  Future<void> seek(Duration at) async {
    events.add('seek ${at.inSeconds}');
  }

  @override
  Future<void> dismiss() async {
    events.add('stop');
  }

  @override
  void setShuffle(bool v) => events.add('shuffle $v');
  @override
  void setRepeat(QueueRepeat m) => events.add('repeat ${m.name}');
}

void main() {
  testWidgets(
    'iOS mixer bridge updates lock screen metadata and stops at a track boundary',
    (tester) async {
      const channel = MethodChannel('app.sidewave/mixer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final plans = <List>[];
      double now = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'load') {
          final ids = call.arguments['ids'] as List;
          plans.add(ids);
          now = (call.arguments['at'] as int).toDouble();
          return [
            for (final (i, _) in ids.indexed) [i * 4000, 5000],
          ];
        }
        if (call.method == 'read') return now;
        return null;
      });
      final store = AccountStore({}, 'Listener', () {});
      final media = SystemMedia();
      final app = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          systemMediaProvider.overrideWithValue(media),
        ],
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        app.read(soundProvider.notifier).change(mode: TransitionMode.crossfade);
        final player = app.read(previewPlayerProvider.notifier);
        await player.playFrom(
          catalog.first,
          catalog.take(3).toList(),
          source: 'playlist:mobile',
          title: 'Mobile',
        );
        expect(plans.last, hasLength(3));
        expect(media.mediaItem.value?.title, 'Violet Skies');
        now = 4200;
        await tester.pump(const Duration(milliseconds: 60));
        expect(media.mediaItem.value?.title, 'The Long Way');
        expect(media.playbackState.value.queueIndex, 1);
        expect(player.position.inMilliseconds, 200);
        await media.seek(const Duration(milliseconds: 900));
        expect(player.position.inMilliseconds, 900);
        app.read(sleepTimerProvider.notifier).afterTrack();
        await tester.pump();
        expect(plans.last, ['the-long-way']);
        now = 5001;
        await tester.pump(const Duration(milliseconds: 60));
        expect(media.playbackState.value.playing, isFalse);
        expect(app.read(sleepTimerProvider), isNull);
        expect(app.read(playLogProvider), hasLength(2));
        await media.stop();
        expect(media.mediaItem.value, isNull);
      } finally {
        app.dispose();
        await tester.pump();
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
  test('system media dispatches lock screen transport events to the attached account only', () async {
    final commands = _Commands();
    final media = SystemMedia()..target = commands;
    await media.play();
    await media.seek(const Duration(seconds: 2));
    await media.skipToNext();
    await media.skipToPrevious();
    await media.setRepeatMode(AudioServiceRepeatMode.one);
    await media.setShuffleMode(AudioServiceShuffleMode.all);
    await media.pause();
    await media.stop();
    media.target = null;
    await media.play();
    expect(commands.events, [
      'play',
      'seek 2',
      'skip 1',
      'skip -1',
      'repeat one',
      'shuffle true',
      'pause',
      'stop',
    ]);
  });
  test('all samples have timed lines and exact boundaries follow seeking', () {
    expect(demoLines.keys, unorderedEquals(catalog.map((t) => t.id)));
    expect(lineIndex(0, 0, 4), -1);
    expect(lineIndex(1250, 5000, 4), 1);
    expect(lineIndex(1249, 5000, 4), 0);
    expect(lineIndex(5000, 5000, 4), 3);
  });
  test('decoded frame offsets define the title change on a crossfade', () {
    final plan = MixSpan.parse([
      [0, 5500],
      [4500.25, 6000],
    ]);
    expect(MixSpan.indexAt(plan, 4500), 0);
    expect(MixSpan.indexAt(plan, 4501), 1);
    expect(plan.last.length, 6000);
  });
  test('sound preferences persist and reject invalid values', () {
    final store = AccountStore({}, 'Tester', () {});
    final app = ProviderContainer.test(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    final edit = app.read(soundProvider.notifier);
    edit.change(mode: TransitionMode.crossfade, fade: 2500, bands: [-8, 1, 6]);
    final restored = Sound.decode(store.document()['sound']);
    expect(restored.processed, true);
    expect(restored.fade, 2000);
    expect(restored.bands, [-6, 1, 6]);
    expect(Sound.decode({'mode': 'bogus'}).processed, false);
    edit.change(mode: TransitionMode.standard, bands: [0, 0, 0]);
    expect(app.read(soundProvider).processed, isFalse);
  });
  test(
    'rolling chart includes local calendar boundaries and repeat listens',
    () {
      final now = DateTime(2026, 1, 2, 0, 1);
      final log = [
        for (final n in [0, 0, 1, 6, 7])
          (releaseId: 'blue-hour', playedAt: DateTime(2026, 1, 2 - n)),
      ];
      final week = PlaySummary(log, now);
      expect(week.total, 4);
      expect(week.daily, [1, 0, 0, 0, 0, 1, 2]);
      expect(PlaySummary(log, now, week: false).total, 5);
    },
  );
  test('plays are capped independently of deduplicated history', () {
    final store = AccountStore({}, 'Tester', () {});
    final app = ProviderContainer.test(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    final history = app.read(listeningHistoryProvider.notifier);
    for (int i = 0; i < 203; i++) {
      history.record('glass-hours');
    }
    expect(app.read(listeningHistoryProvider), hasLength(1));
    expect(app.read(playLogProvider), hasLength(200));
    expect(store.document()['plays'], hasLength(200));
  });
  test('end of track replaces a countdown and extending adds five minutes', () {
    final app = ProviderContainer.test();
    final timer = app.read(sleepTimerProvider.notifier);
    timer.start(const Duration(minutes: 8));
    timer.extend();
    expect(
      app.read(sleepTimerProvider)!.duration.inSeconds,
      inInclusiveRange(777, 780),
    );
    timer.afterTrack();
    expect(app.read(sleepTimerProvider)!.duration, Duration.zero);
    timer.cancel();
    expect(app.read(sleepTimerProvider), isNull);
  });
  testWidgets('choose crossfade and a preset, then reset the effects', (
    t,
  ) async {
    await openScreen(t, '/now-playing/sound', size: const Size(393, 852));
    await tapText(t, 'Crossfade');
    await tapText(t, 'Acoustic');
    expect(find.text('1.00 s overlap'), findsOneWidget);
    expect(find.text('+2 dB'), findsOneWidget);
    await tapText(t, 'Reset');
    expect(find.text('0 dB'), findsNWidgets(3));
  });
  testWidgets('end of track can be canceled on a compact phone', (t) async {
    await openScreen(t, '/now-playing/queue/sleep-timer');
    await t.scrollUntilVisible(
      find.text('End of track'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(t, 'End of track');
    expect(
      find.text('Playback will stop at the end of this track.'),
      findsOneWidget,
    );
    await tapText(t, 'Cancel timer');
    expect(find.text('Duration'), findsOneWidget);
  });
}
