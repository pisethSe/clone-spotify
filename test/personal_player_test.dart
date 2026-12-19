import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/catalog/music_catalog.dart';
import 'package:sidewave/features/player/audio_output.dart';
import 'package:sidewave/features/player/mini_preview_bar.dart';
import 'package:sidewave/features/player/now_playing_page.dart';
import 'package:sidewave/features/player/player_motion.dart';
import 'package:sidewave/features/player/player_preferences.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';
import 'package:sidewave/features/player/preview_queue_page.dart';
import 'package:sidewave/features/player/system_media.dart';
import 'package:sidewave/main.dart';

class _Device extends Fake implements AudioDevice {
  _Device(this.name, this.isOutput);
  @override
  final String name;
  @override
  final bool isOutput;
}

class _Player extends PreviewPlayer {
  @override
  AudioPreview build() => (release: catalog[0], status: PreviewStatus.paused);
  @override
  Stream<Duration> get positions => const Stream.empty();
}

Future<ProviderContainer> launch(
  WidgetTester t, {
  bool reduce = false,
  bool tiny = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = tiny ? const Size(320, 568) : const Size(393, 852);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  if (tiny) {
    t.platformDispatcher.textScaleFactorTestValue = 1.75;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final store = AccountStore(
    {
      'profile': {'complete': true, 'reduceMotion': reduce},
    },
    'Guest',
    () {},
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        previewPlayerProvider.overrideWith(_Player.new),
      ],
      child: const SidewaveApp(),
    ),
  );
  await t.pumpAndSettle();
  final mini = find.byType(MiniPreviewBar);
  final container = ProviderScope.containerOf(t.element(mini));
  await t.tap(
    find.descendant(of: mini, matching: find.text(catalog.first.title)),
  );
  return container;
}

void main() {
  test('drag release distinguishes short pulls, fast flicks and reversals', () {
    expect(shouldMinimize(.21, 45), isFalse);
    expect(shouldMinimize(.35, 0), isTrue);
    expect(shouldMinimize(.12, 730), isTrue);
    expect(shouldMinimize(.47, -480), isFalse);
    expect(settleQueue(.67, -710, wasExpanded: false), QueueStop.expanded);
    expect(settleQueue(.70, 0, wasExpanded: false), QueueStop.compact);
    expect(settleQueue(.89, 540, wasExpanded: true), QueueStop.compact);
    expect(settleQueue(.6, 640, wasExpanded: false), QueueStop.closed);
    expect(settleQueue(.36, 15, wasExpanded: true), QueueStop.closed);
  });

  test(
    'speed and haptics decode unsupported values without losing valid switches',
    () {
      expect(decodePlayerPreferences(null), defaultPlayerPreferences);
      for (final speed in [0, -1, 1.3, '1.5', double.nan, double.infinity]) {
        final prefs = decodePlayerPreferences({
          'speed': speed,
          'haptics': false,
        });
        expect(prefs.speed, 1);
        expect(prefs.haptics, isFalse);
      }
      for (final speed in musicSpeeds) {
        final p = (speed: speed, haptics: false, expandedQueue: true);
        expect(decodePlayerPreferences(encodePlayerPreferences(p)), p);
      }
    },
  );

  test('music controls persist once per change and remain independent of spoken audio', () {
    int edits = 0;
    final store = AccountStore({}, 'Ada', () => edits++);
    final c = ProviderContainer.test(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    expect(c.read(previewSpeedProvider), 1);
    final speed = c.read(previewSpeedProvider.notifier);
    speed.select(1.5);
    speed.select(1.5);
    speed.select(1.8);
    c
        .read(playerPreferencesProvider.notifier)
        .change(haptics: false, expandedQueue: true);
    expect(edits, 2);
    expect(c.read(previewSpeedProvider), 1.5);
    final saved = store.document();
    expect(saved['spoken']['speed'], 1.0);
    final otherDevice = AccountStore(saved, 'Ada', () {});
    expect(decodePlayerPreferences(otherDevice.read(playerPreferenceKey)), (
      speed: 1.5,
      haptics: false,
      expandedQueue: true,
    ));
    expect(
      AccountStore({}, 'Bea', () {}).document()['playerPrefs'],
      encodePlayerPreferences(defaultPlayerPreferences),
    );
  });

  test('guest restores settings from device storage only', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LocalStore(await SharedPreferences.getInstance());
    final c = ProviderContainer.test(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    c
        .read(playerPreferencesProvider.notifier)
        .change(speed: .75, expandedQueue: true);
    await store.flush();
    final reopened = LocalStore(await SharedPreferences.getInstance());
    expect(
      decodePlayerPreferences(reopened.read(playerPreferenceKey)).speed,
      .75,
    );
    expect(
      decodePlayerPreferences(reopened.read(playerPreferenceKey)).expandedQueue,
      isTrue,
    );
  });

  test('a drop changes only upcoming songs, rejects stale and invalid indexes, and restores in order', () {
    final local = AccountStore({}, 'A', () {});
    final c = ProviderContainer.test(
      overrides: [localStoreProvider.overrideWithValue(local)],
    );
    final before = c.read(previewQueueOrderProvider);
    final controller = c.read(previewQueueOrderProvider.notifier);
    final active = catalog[2].id;
    expect(controller.moveUpcoming(before, active, 1, 0), isTrue);
    final changed = c.read(previewQueueOrderProvider);
    expect(changed.take(3), orderedEquals(catalog.take(3)));
    expect(changed[3], catalog[4]);
    expect(changed[4], catalog[3]);
    expect(controller.moveUpcoming(before, active, 0, 2), isFalse);
    expect(controller.moveUpcoming(changed, 'missing', 0, 1), isFalse);
    expect(controller.moveUpcoming(changed, active, -1, 1), isFalse);
    expect(
      controller.moveUpcoming(changed, active, 0, changed.length - 3),
      isFalse,
    );
    final restored = ProviderContainer.test(
      overrides: [localStoreProvider.overrideWithValue(local)],
    );
    expect(restored.read(previewQueueOrderProvider), orderedEquals(changed));
  });

  test('current route names include outputs only and remove duplicates', () {
    expect(
      audioOutputName([_Device('Microphone', false)]),
      'System audio output',
    );
    expect(
      audioOutputName([
        _Device('Mic', false),
        _Device('  Kitchen ', true),
        _Device('Kitchen', true),
        _Device('', true),
        _Device('Office', true),
      ]),
      'Kitchen, Office',
    );
  });

  test(
    'lock screen uses only local cover paths and resets album artwork on stop',
    () {
      final media = SystemMedia(
        coverPaths: {
          '8': '/Bundle/cover 8.jpg',
          '10': 'https://invalid.local/x',
        },
      );
      final music = MusicCatalog.expanded;
      final order = PlaybackQueue(music.tracks);
      media.update(
        order: order,
        release: catalog.first,
        catalog: music,
        playing: true,
        buffering: false,
        position: const Duration(seconds: 1),
        length: const Duration(seconds: 8),
        speed: 1.25,
      );
      expect(media.mediaItem.value?.artUri, Uri.file('/Bundle/cover 8.jpg'));
      expect(
        media.queue.value.firstWhere((t) => t.id == 'neon-rain').artUri,
        media.mediaItem.value?.artUri,
      );
      expect(media.queue.value[1].artUri, isNull);
      expect(media.playbackState.value.speed, 1.25);
      media.reset();
      expect(media.mediaItem.value, isNull);
    },
  );

  testWidgets(
    'Now Playing slides up, tracks a pull, returns on cancellation and minimizes on a longer pull',
    (t) async {
      await launch(t);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final page = find.byType(NowPlayingPage);
      expect(t.getTopLeft(page).dy, inExclusiveRange(0, 852));
      await t.pumpAndSettle();
      expect(t.getTopLeft(page).dy, closeTo(0, .01));
      final surface = find
          .descendant(of: page, matching: find.byType(AspectRatio))
          .first;
      final gesture = await t.startGesture(t.getCenter(surface));
      await gesture.moveBy(const Offset(0, 32));
      await t.pump();
      await gesture.moveBy(const Offset(0, 87));
      await t.pump();
      expect(t.getTopLeft(page).dy, greaterThan(60));
      await gesture.cancel();
      await t.pumpAndSettle();
      expect(t.getTopLeft(page).dy, closeTo(0, .01));
      await t.fling(surface, const Offset(0, 290), 840);
      await t.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byType(MiniPreviewBar), findsOneWidget);
    },
  );

  testWidgets(
    'queue drag snaps, reorders upcoming items, remembers height and dismisses without stopping',
    (t) async {
      final c = await launch(t);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Preview queue'));
      await t.pumpAndSettle();
      await t.fling(
        find.bySemanticsLabel('Expand queue'),
        const Offset(0, -210),
        930,
      );
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Collapse queue'), findsOneWidget);
      expect(c.read(playerPreferencesProvider).expandedQueue, isTrue);
      final grip = find.descendant(
        of: find.byKey(const ValueKey('glass-hours')),
        matching: find.byIcon(Icons.drag_handle_rounded),
      );
      await t.timedDrag(
        grip,
        const Offset(0, -84),
        const Duration(milliseconds: 480),
      );
      await t.pumpAndSettle();
      expect(c.read(previewQueueOrderProvider)[1], catalog[2]);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Preview queue'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Collapse queue'));
      await t.pumpAndSettle();
      await t.fling(
        find.bySemanticsLabel('Expand queue'),
        const Offset(0, 180),
        910,
      );
      await t.pumpAndSettle();
      expect(find.byType(PreviewQueuePage), findsNothing);
      expect(c.read(previewPlayerProvider)?.release, catalog[0]);
    },
  );

  testWidgets(
    'Reduce Motion opens the player immediately and keeps the queue usable with large text',
    (t) async {
      await launch(t, reduce: true, tiny: true);
      await t.pump();
      expect(t.getTopLeft(find.byType(NowPlayingPage)).dy, 0);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Preview queue'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Expand queue'));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Collapse queue'), findsOneWidget);
      Finder inQueue(String tooltip) => find.descendant(
        of: find.byType(PreviewQueuePage),
        matching: find.byTooltip(tooltip),
      );
      await t.tap(inQueue('Repeat off'));
      await t.pumpAndSettle();
      expect(inQueue('Repeat all'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('player feedback follows the personal iOS haptics switch', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final messenger = t.binding.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add(call.arguments as String);
      }
      return null;
    });
    try {
      final c = await launch(t);
      await t.pumpAndSettle();
      calls.clear();
      await t.tap(find.byTooltip('Save to library'));
      await t.pumpAndSettle();
      expect(calls, ['HapticFeedbackType.lightImpact']);
      c.read(playerPreferencesProvider.notifier).change(haptics: false);
      await t.tap(find.byTooltip('Remove from library'));
      await t.pumpAndSettle();
      expect(calls, hasLength(1));
    } finally {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
