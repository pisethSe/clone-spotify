import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/catalog/release_page.dart';
import 'package:sidewave/features/library/library_page.dart';
import 'package:sidewave/features/library/playlist_page.dart';
import 'package:sidewave/features/player/mini_preview_bar.dart';
import 'package:sidewave/features/player/edit_queue_page.dart';
import 'package:sidewave/features/player/now_playing_page.dart';
import 'package:sidewave/features/player/playback_speed_page.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';
import 'package:sidewave/features/player/preview_queue_page.dart';
import 'package:sidewave/features/player/sleep_timer_page.dart';
import 'package:sidewave/features/podcasts/podcast_episode_page.dart';
import 'package:sidewave/features/search/search_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sidewave/main.dart';

Future<void> launch(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  LocalStore? store,
  PreviewPlayer Function()? player,
  bool startAtSetup = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (store != null) localStoreProvider.overrideWithValue(store),
        if (player != null) previewPlayerProvider.overrideWith(player),
      ],
      child: const SidewaveApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (startAtSetup) {
    GoRouter.of(tester.element(find.text('Find your next favorite.')))
        .go('/setup');
    await tester.pumpAndSettle();
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> tapTab(WidgetTester tester, String text) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(text)),
  );
  await tester.pumpAndSettle();
}

class _QueueTestPlayer extends PreviewPlayer {
  @override
  AudioPreview build() => (release: catalog[2], status: PreviewStatus.paused);

  @override
  Stream<Duration> get positions => const Stream.empty();

  @override
  Future<void> start(Release release) async {
    state = (release: release, status: PreviewStatus.playing);
  }

  @override
  Future<void> toggle(Release release) async {
    state = (
      release: release,
      status: state?.status == PreviewStatus.playing
          ? PreviewStatus.paused
          : PreviewStatus.playing,
    );
  }
}

Future<void> openScreen(
  WidgetTester tester,
  String path, {
  Map<String, Object> seed = const {},
  Size size = const Size(320, 568),
}) async {
  SharedPreferences.setMockInitialValues({
    'sidewave.profile.v1': '{"onboarded":true}',
    ...seed,
  });
  await launch(
    tester,
    store: LocalStore(await SharedPreferences.getInstance()),
    startAtSetup: false,
    size: size,
  );
  GoRouter.of(tester.element(find.byType(NavigationBar))).go(path);
  await tester.pumpAndSettle();
}

Future<void> checkSharing(
  WidgetTester tester,
  String label,
  String expected,
) async {
  String? copied;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied = (call.arguments as Map)['text'] as String;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  await tester.tap(find.byTooltip(label));
  await tester.pumpAndSettle();
  expect(find.text(label), findsOneWidget);
  await tapText(tester, 'Copy details');
  expect(copied, expected);
  await tester.tap(find.byTooltip('Close share sheet'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Playlist play selects the collection and cycles modes without changing the current track',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
        'sidewave.playlists.v1': '[{"id":"m","name":"Night drive","releaseIds":["violet-skies","night-service","blue-hour"]}]',
      });
      await launch(
        t,
        store: LocalStore(await SharedPreferences.getInstance()),
        player: _QueueTestPlayer.new,
        startAtSetup: false,
      );
      final context = t.element(find.byType(MiniPreviewBar));
      final container = ProviderScope.containerOf(context);
      final router = GoRouter.of(context);
      router.go('/library/playlist/m');
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Play sample'));
      await t.pumpAndSettle();
      expect(container.read(previewQueueOrderProvider).length, 3);
      expect(container.read(previewPlayerProvider)?.release.id, 'violet-skies');
      router.go('/now-playing');
      await t.pumpAndSettle();
      expect(find.text('Night drive'), findsOneWidget);
      for (final name in ['Shuffle', 'Repeat off', 'Repeat all']) {
        await t.tap(find.byTooltip(name));
        await t.pumpAndSettle();
      }
      expect(find.byTooltip('Repeat one'), findsOneWidget);
      expect(
        container.read(previewQueueOrderProvider).first.id,
        'violet-skies',
      );
      await t.tap(find.byTooltip('Turn off shuffle'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Next sample'));
      await t.pumpAndSettle();
      expect(find.text('Night Service'), findsOneWidget);
      await t.fling(find.byType(AspectRatio).first, const Offset(-150, 0), 700);
      await t.pumpAndSettle();
      expect(find.text('Blue Hour'), findsOneWidget);
    },
  );
  testWidgets(
    'Queue menu supports moving, removing and undoing without losing playback',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
      });
      await launch(
        t,
        store: LocalStore(await SharedPreferences.getInstance()),
        player: _QueueTestPlayer.new,
        startAtSetup: false,
      );
      final context = t.element(find.byType(MiniPreviewBar));
      final container = ProviderScope.containerOf(context);
      GoRouter.of(context).go(PreviewQueuePage.path);
      await t.pumpAndSettle();
      Future<void> action(String name) async {
        await t.tap(find.byTooltip('Queue options for Night Service'));
        await t.pumpAndSettle();
        await tapText(t, name);
      }

      await action('Play next');
      expect(container.read(previewQueueOrderProvider)[3].id, 'night-service');
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
      await action('Remove from queue');
      expect(find.text('Night Service'), findsNothing);
      await tapText(t, 'Undo');
      expect(find.text('Night Service'), findsOneWidget);
      expect(container.read(previewPlayerProvider)?.release.id, 'glass-hours');
      await tapText(t, 'All samples');
      expect(container.read(previewQueueOrderProvider), orderedEquals(catalog));
    },
  );
  testWidgets('A stopped listener builds a new queue from Home', (t) async {
    await openScreen(t, '/home', size: const Size(393, 852));
    await t.tap(find.byTooltip('Options for Violet Skies'));
    await t.pumpAndSettle();
    await tapText(t, 'Add to queue');
    await tapText(t, 'View queue');
    expect(find.byType(PreviewQueuePage), findsOneWidget);
    expect(find.text('Your queue'), findsOneWidget);
    expect(find.text('Violet Skies'), findsOneWidget);
    expect(find.text('The Long Way'), findsNothing);
  });

  testWidgets('Home mix opens, saves its tracks, and appears as a playlist', (
    t,
  ) async {
    await openScreen(t, '/home', size: const Size(393, 852));
    await tapText(t, 'Nova Lane Mix');
    expect(find.byTooltip('Play mix'), findsOneWidget);
    await t.tap(find.byTooltip('Save as playlist'));
    await t.pumpAndSettle();
    expect(find.byType(PlaylistPage), findsOneWidget);
    expect(find.text('Violet Skies'), findsWidgets);
    expect(find.text('Glass Hours'), findsWidgets);
  });
  testWidgets('Home shortcuts open the plan and shared playlist screens', (
    t,
  ) async {
    await openScreen(t, '/home');
    await tapTab(t, 'Premium');
    expect(find.text('Change plan'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapTab(t, 'Create');
    expect(find.text('Create something'), findsOneWidget);
    expect(find.text('Record a clip'), findsOneWidget);
    await tapText(t, 'Shared playlist');
    expect(find.text('Shared playlists'), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
  });
  testWidgets('Home player swipes switch tracks and expand the player', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    await launch(
      t,
      store: LocalStore(await SharedPreferences.getInstance()),
      player: _QueueTestPlayer.new,
      startAtSetup: false,
    );
    final mini = find.byType(MiniPreviewBar);
    for (final (direction, expected) in [(-1, catalog[3]), (1, catalog[2])]) {
      await t.fling(mini, Offset(direction * 120.0, 0), 700);
      await t.pumpAndSettle();
      expect(
        find.descendant(of: mini, matching: find.text(expected.title)),
        findsOneWidget,
      );
    }
    await t.fling(mini, const Offset(0, -130), 700);
    await t.pumpAndSettle();
    expect(find.byType(NowPlayingPage), findsOneWidget);
  });
  testWidgets('Episode picker replaces the playing episode in the same show', (
    t,
  ) async {
    await openScreen(
      t,
      '/home/podcast/deep-cut/episode/the-sound-of-an-empty-room',
    );
    await t.tap(find.byTooltip('More from this show'));
    await t.pumpAndSettle();
    await t.tap(find.text('A chorus on the last train').last);
    await t.pumpAndSettle();
    expect(
      t.widget<PodcastEpisodePage>(find.byType(PodcastEpisodePage)).episodeId,
      'a-chorus-on-the-last-train',
    );
  });
  testWidgets('Studio clip flows from trim to local preview', (tester) async {
    await openScreen(tester, '/record', size: const Size(393, 852));
    await tester.tap(find.byTooltip('Edit clip'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Trim to selection');
    await tapText(tester, 'Text');
    await tapText(tester, 'First take');
    await tester.tap(find.byTooltip('Review clip'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Studio night');
    await tapText(tester, 'Who can listen?');
    await tapText(tester, 'Only me');
    await tapText(tester, 'Upload clip');
    expect(find.text('Studio night'), findsOneWidget);
    expect(find.text('First take'), findsOneWidget);
  });
  testWidgets('Studio calendar switches month and adds a local reminder', (
    tester,
  ) async {
    await openScreen(tester, '/calendar', size: const Size(393, 852));
    await tapText(tester, 'Add to calendar');
    expect(find.text('Added to calendar'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('Maré Sol'), findsOneWidget);
    await tapText(tester, '12');
    expect(find.text('June Harbor'), findsOneWidget);
  });
  testWidgets('Studio asks for music and cycles through suggestions', (
    tester,
  ) async {
    await openScreen(tester, '/ask', size: const Size(393, 852));
    await tester.enterText(find.byType(TextField), 'Jazz');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Blue Hour'), findsOneWidget);
    await tapText(tester, 'More like these');
    expect(find.text('Blue Hour'), findsNothing);
  });

  testWidgets('Listening membership and preview choices', (tester) async {
    await openScreen(tester, '/membership', size: const Size(393, 852));
    await tapText(tester, 'Change plan');
    await tapText(tester, 'Duo');
    await tapText(tester, 'Continue with Duo');
    await tapText(tester, 'Browse music');
    expect(find.text('Browse artists'), findsOneWidget);
  });
  testWidgets('Listening downloads, paused state and offline recovery', (
    tester,
  ) async {
    await openScreen(tester, '/downloads', size: const Size(393, 852));
    await tester.tap(find.byTooltip('Pause download'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    await tapText(tester, 'Podcasts');
    await tester.tap(find.byTooltip('Retry download'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Try again');
    expect(find.text('32%'), findsOneWidget);
  });
  testWidgets('Listening dashboard and editable goal', (tester) async {
    await openScreen(tester, '/activity', size: const Size(393, 852));
    await tapText(tester, 'Month');
    expect(find.text('48 hours 20 minutes'), findsOneWidget);
    await tapText(tester, 'Weekly goal');
    await tapText(tester, 'Edit goal');
    await tapText(tester, '5 episodes');
    expect(find.text('60%'), findsOneWidget);
  });

  testWidgets('People open messages, send locally and follow a listener', (
    tester,
  ) async {
    await openScreen(tester, '/home', size: const Size(393, 852));
    await tester.tap(find.byTooltip('Messages'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Unread');
    await tapText(tester, 'Rae Morgan');
    await tester.enterText(find.byType(TextField), 'Nice track');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Nice track'), findsOneWidget);
    await tester.tap(find.byTooltip('Conversation options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'View profile');
    await tapText(tester, 'Follow');
    await tapText(tester, '39 followers');
    await tester.enterText(find.byType(TextField), 'Jules');
    await tester.pumpAndSettle();
    expect(find.text('Jules Song'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Following'));
    await tester.pumpAndSettle();
    expect(find.text('Jules Song'), findsOneWidget);
  });
  testWidgets('People post, like and hide comments', (tester) async {
    await openScreen(tester, '/comments', size: const Size(393, 852));
    await tapText(tester, '18');
    expect(find.text('19'), findsOneWidget);
    await tester.tap(find.byTooltip('Options for Rae Morgan'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Spam');
    expect(find.text('Rae Morgan'), findsNothing);
    await tester.enterText(find.byType(TextField), 'I liked the chorus');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('I liked the chorus'), findsOneWidget);
  });

  testWidgets(
    'Concerts restore saved dates on startup with an unknown id in local storage',
    (tester) async {
      await openScreen(
        tester,
        '/search/events/saved',
        seed: {'sidewave.events.v1': '["removed-id","nova-fox","nova-echo"]'},
        size: const Size(390, 844),
      );
      expect(find.text('January 2027'), findsOneWidget);
      expect(find.text('February 2027'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove Nova Lane · Jan 15'));
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsNothing);
      expect(find.byTooltip('Remove Nova Lane · Feb 19'), findsOneWidget);
      final store = ProviderScope.containerOf(
        tester.element(find.byType(NavigationBar)),
        listen: false,
      ).read(localStoreProvider);
      await store.flush();
      expect(store.read('sidewave.events.v1'), ['nova-fox']);
    },
  );
  testWidgets(
    'Concerts open from Home artist pages and return to the same profile',
    (tester) async {
      await openScreen(
        tester,
        '/home/artist/nova-lane',
        size: const Size(393, 852),
      );
      await tapText(tester, 'Tour dates');
      expect(find.text('Echo Hall · San Francisco'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Similar artists'), findsOneWidget);
      expect(find.text('Follow artist'), findsOneWidget);
    },
  );

  testWidgets('Concerts browse by city and month, save and remove', (
    tester,
  ) async {
    await openScreen(tester, '/search', size: const Size(390, 844));
    await tapText(tester, 'Live events');
    await tapText(tester, 'San Francisco');
    await tapText(tester, 'Oakland');
    expect(find.text('Saint Static'), findsOneWidget);
    await tapText(tester, 'February');
    expect(find.text('Saint Static'), findsNothing);
    await tester.tap(find.byTooltip('Save Nova Lane · Feb 19'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Saved events'));
    await tester.pumpAndSettle();
    expect(find.text('February 2027'), findsOneWidget);
    await tapText(tester, 'Nova Lane');
    expect(find.text('Saved'), findsOneWidget);
    await tapText(tester, 'Saved');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapText(tester, 'Browse live events');
    expect(find.text('Oakland'), findsOneWidget);
    await tapText(tester, 'Following');
    await tapText(tester, 'Show all events');
    expect(find.text('Saint Static'), findsOneWidget);
  });

  testWidgets(
    'Concerts detail, venue, sharing and lineup connect on a small phone',
    (tester) async {
      await openScreen(tester, '/search/events/nova-echo');
      await checkSharing(
        tester,
        'Share event',
        'Nova Lane\nFriday, January 15, 2027 · 8 PM\nEcho Hall · San Francisco',
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tapText(tester, 'Save event');
      await tapText(tester, 'San Francisco, CA');
      expect(find.text('Mission District, San Francisco, CA'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Maré Sol'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lineup'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Dream pop');
      await tester.ensureVisible(find.text('Tour dates'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Tour dates');
      expect(find.byTooltip('Remove Nova Lane · Jan 15'), findsOneWidget);
      expect(find.byTooltip('Save Nova Lane · Feb 19'), findsOneWidget);
    },
  );

  testWidgets('Add samples keeps selections across saved and search filters', (
    tester,
  ) async {
    await openScreen(
      tester,
      '/library/playlist/demo',
      seed: {
        'sidewave.playlists.v1':
            '[{"id":"demo","name":"New mix","releaseIds":[]}]',
        'sidewave.saved.v1': '["glass-hours"]',
      },
    );
    await tapText(tester, 'Add samples');
    await tapText(tester, 'Saved');
    await tapText(tester, 'Glass Hours');
    await tapText(tester, 'All samples');
    await tester.enterText(find.byType(TextField), 'mare');
    await tester.pumpAndSettle();
    await tapText(tester, 'Soft Tides');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Selected');
    expect(find.text('Glass Hours'), findsOneWidget);
    expect(find.text('Violet Skies'), findsNothing);
    await tapText(tester, 'Add 2 samples');
    expect(find.text('2 samples'), findsOneWidget);
  });

  testWidgets(
    'Recent searches deduplicate, replay, remove and clear with confirmation',
    (tester) async {
      await openScreen(tester, '/search');
      Future<void> history() async {
        await tester.tap(find.byTooltip('Recent searches'));
        await tester.pumpAndSettle();
      }

      for (final term in ['mare', 'Maré', 'lena']) {
        await tester.enterText(find.byType(TextField), term);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }
      await history();
      expect(find.text('mare'), findsNothing);
      await tapText(tester, 'Maré');
      expect(find.text('Soft Tides'), findsOneWidget);
      await history();
      await tester.tap(find.byTooltip('Remove lena'));
      await tester.pumpAndSettle();
      expect(find.text('lena'), findsNothing);
      await tapText(tester, 'Clear recent searches');
      await tapText(tester, 'Cancel');
      expect(find.text('Maré'), findsOneWidget);
      await tapText(tester, 'Clear recent searches');
      await tapText(tester, 'Clear all');
      expect(find.text('No recent searches'), findsOneWidget);
    },
  );

  testWidgets(
    'Mixed search filters podcast episodes and returns from details',
    (tester) async {
      await openScreen(tester, '/search');
      await tester.enterText(find.byType(TextField), 'lena vale');
      await tester.pumpAndSettle();
      await tapText(tester, 'Episodes (3)');
      expect(find.text('Podcasts'), findsNothing);
      await tapText(tester, 'The sound of an empty room');
      expect(find.byTooltip('Share episode'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('lena vale'), findsOneWidget);
      await tapText(tester, 'Podcasts (1)');
      await tapText(tester, 'Deep Cut');
      expect(find.byTooltip('Share show'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Browse genres'), findsOneWidget);
    },
  );

  testWidgets(
    'Find in playlist combines genre with text search and opens a result',
    (tester) async {
      await openScreen(
        tester,
        '/library/playlist/favorites',
        seed: {
          'sidewave.playlists.v1': '[{"id":"favorites","name":"Test mix","releaseIds":["violet-skies","glass-hours","blue-hour"]}]',
        },
      );
      await tester.tap(find.byTooltip('Find in playlist'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Dream pop');
      await tester.enterText(find.byType(TextField), 'coast');
      await tester.pumpAndSettle();
      await tapText(tester, 'Show all genres');
      await tapText(tester, 'Blue Hour');
      expect(find.byType(ReleasePage), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('coast'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(PlaylistPage), findsOneWidget);
    },
  );

  testWidgets('Playlist editor resets and saves its own draft', (tester) async {
    await openScreen(
      tester,
      '/library/playlist/favorites',
      seed: {
        'sidewave.playlists.v1': '[{"id":"favorites","name":"Test mix","releaseIds":["violet-skies","glass-hours","blue-hour"]}]',
      },
    );
    Future<void> action(String label) async {
      await tester.ensureVisible(find.byTooltip(label));
      await tester.tap(find.byTooltip(label));
      await tester.pumpAndSettle();
    }

    await action('Playlist options');
    await tapText(tester, 'Edit playlist');
    await action('Remove Glass Hours');
    await tapText(tester, 'Reset');
    expect(find.text('Glass Hours'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Enter a playlist name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Lunar mix');
    await action('Remove Glass Hours');
    await action('Move Blue Hour up');
    await tapText(tester, 'Save changes');
    expect(find.text('Lunar mix'), findsOneWidget);
    expect(find.text('Glass Hours'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Blue Hour')).dy,
      lessThan(tester.getTopLeft(find.text('Violet Skies')).dy),
    );
    await action('Playlist options');
    await tapText(tester, 'Edit playlist');
    await action('Remove Violet Skies');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Violet Skies'), findsOneWidget);
  });

  testWidgets(
    'Saved releases filters and sorts saved items, including last removal',
    (tester) async {
      await openScreen(
        tester,
        '/library',
        seed: {'sidewave.saved.v1': '["glass-hours","violet-skies"]'},
      );
      await tapText(tester, 'See all');
      expect(
        tester.getTopLeft(find.text('Violet Skies')).dy,
        lessThan(tester.getTopLeft(find.text('Glass Hours')).dy),
      );
      await tapText(tester, 'Recently saved');
      await tapText(tester, 'Title');
      expect(
        tester.getTopLeft(find.text('Glass Hours')).dy,
        lessThan(tester.getTopLeft(find.text('Violet Skies')).dy),
      );
      await tester.enterText(find.byType(TextField), 'electronic');
      await tester.pumpAndSettle();
      expect(find.text('Violet Skies'), findsNothing);
      await tapText(tester, 'Glass Hours');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('electronic'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove Glass Hours from library'));
      await tester.pumpAndSettle();
      expect(find.text('No saved releases match your search.'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove Violet Skies from library'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Browse releases');
      expect(find.text('Browse artists'), findsOneWidget);
    },
  );

  testWidgets(
    'Similar artists opens a related profile and preserves follow state',
    (tester) async {
      await openScreen(
        tester,
        '/home/artist/nova-lane',
        size: const Size(390, 844),
      );
      await tapText(tester, 'Similar artists');
      await tester.tap(find.byTooltip('Follow Violet Relay'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Violet Relay');
      expect(find.text('Following'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Unfollow Violet Relay'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Share artist'), findsOneWidget);
    },
  );

  testWidgets('Browse artists filters, follows and returns from an artist', (
    tester,
  ) async {
    await openScreen(tester, '/search');
    await tapText(tester, 'Browse artists');
    await tapText(tester, 'Following');
    expect(find.text('Follow an artist to see them here.'), findsOneWidget);
    await tapText(tester, 'Discover');
    await tester.enterText(find.byType(TextField), 'mare');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Follow Maré Sol'));
    await tester.pumpAndSettle();
    expect(find.text('No artists match your search.'), findsOneWidget);
    await tapText(tester, 'Following');
    await tapText(tester, 'Maré Sol');
    expect(find.byTooltip('Share artist'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unfollow Maré Sol'), findsOneWidget);
    expect(find.text('mare'), findsOneWidget);
  });

  testWidgets('Share artist copies name and genre without changing follows', (
    tester,
  ) async {
    await openScreen(tester, '/search/artist/mare-sol');
    await tapText(tester, 'Follow artist');
    await checkSharing(tester, 'Share artist', 'Maré Sol\nArtist · R&B');
    expect(find.text('Following'), findsOneWidget);
  });

  testWidgets('Share show keeps the About tab open', (tester) async {
    await openScreen(tester, '/home/podcast/deep-cut');
    await tapText(tester, 'About');
    await checkSharing(
      tester,
      'Share show',
      'Deep Cut — Lena Vale\nMusic · Podcast',
    );
    expect(find.textContaining('Lena Vale asks'), findsOneWidget);
  });

  testWidgets('setup enforces the artist minimum and personalizes Home', (
    tester,
  ) async {
    await launch(tester);
    final continueButton = find.widgetWithText(FilledButton, 'Choose podcasts');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'not found');
    await tester.pumpAndSettle();
    expect(find.text('No matches. Try another search.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mare');
    await tester.pumpAndSettle();
    await tapText(tester, 'Maré Sol');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Violet Relay');
    await tapText(tester, 'West of Arden');
    expect(find.text('3 artists selected'), findsOneWidget);

    await tapText(tester, 'Choose podcasts');
    await tapText(tester, 'Deep Cut');
    await tapText(tester, 'Back to artists');
    expect(find.text('3 artists selected'), findsOneWidget);
    await tapText(tester, 'Choose podcasts');
    expect(find.text('1 podcast selected'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Finish setup'));
    await tester.pump();
    expect(find.text('Preparing your mix'), findsOneWidget);
    expect(find.text('Go to Home'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Preparing your mix'), findsNothing);
    expect(find.text('Deep Cut'), findsOneWidget);
    await tapText(tester, 'Edit listening preferences');
    expect(find.text('3 artists selected'), findsOneWidget);
    await tapText(tester, 'Finish with artists');
    expect(find.text('Deep Cut'), findsNothing);
    await tapText(tester, 'Go to Home');
    expect(find.text('FROM YOUR PICKS'), findsOneWidget);
    expect(find.text('Glass Hours'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets(
    'saving a search result updates Library and preserves the search',
    (tester) async {
      await launch(tester, size: const Size(320, 568));
      await tester.tap(find.text('Skip for now'));
      await tester.pump();
      expect(find.text('Preparing your mix'), findsNothing);
      await tapText(tester, 'Go to Home');
      await tapTab(tester, 'Search');
      await tester.enterText(find.byType(TextField), 'glass');
      await tester.pumpAndSettle();
      expect(find.text('Glass Hours'), findsOneWidget);
      await tester.tap(find.byTooltip('Save Glass Hours to library'));
      await tester.pumpAndSettle();
      await tapTab(tester, 'Library');
      expect(find.text('Glass Hours'), findsOneWidget);
      await tapTab(tester, 'Search');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'glass',
      );
      await tapText(tester, 'Glass Hours');
      await tapText(tester, 'Remove from library');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapTab(tester, 'Library');
      await tester.scrollUntilVisible(
        find.text('Your saved releases go here'),
        120,
        scrollable: find.descendant(
          of: find.byType(LibraryPage),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('Your saved releases go here'), findsOneWidget);
    },
  );

  testWidgets('reduced motion goes directly to the setup confirmation', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await launch(tester);
    await tapText(tester, 'Nova Lane');
    await tapText(tester, 'Orchard Vale');
    await tapText(tester, 'Saint Static');
    await tester.tap(find.text('Finish with artists'));
    await tester.pump();
    expect(find.text('Preparing your mix'), findsNothing);
    expect(find.text('Go to Home'), findsOneWidget);
  });

  testWidgets('a release can be added to a playlist from Search', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.playlists.v1':
          '[{"id":"night-drive","name":"Night drive","releaseIds":[]}]',
    });
    await launch(
      tester,
      size: const Size(320, 568),
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
    );
    await tapTab(tester, 'Search');
    await tester.enterText(find.byType(TextField), 'glass');
    await tester.pumpAndSettle();
    await tapText(tester, 'Glass Hours');
    expect(find.text('Single · Electronic'), findsOneWidget);
    final addToPlaylist = find.byTooltip('Add to playlist');
    await tester.drag(
      find.descendant(
        of: find.byType(ReleasePage),
        matching: find.byType(ListView),
      ),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    await tester.tap(addToPlaylist);
    await tester.pumpAndSettle();
    await tapText(tester, 'Night drive');
    expect(find.text('Added to Night drive'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.tap(addToPlaylist);
    await tester.pumpAndSettle();
    expect(find.text('Already added'), findsOneWidget);
    await tester.tapAt(const Offset(5, 100));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'glass',
    );
    await tapTab(tester, 'Library');
    await tapText(tester, 'Night drive');
    expect(find.text('1 sample'), findsOneWidget);
    expect(find.text('Glass Hours'), findsOneWidget);
  });

  testWidgets(
    'artists open from releases and search, and following updates Home',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
      });
      await launch(
        tester,
        store: LocalStore(await SharedPreferences.getInstance()),
        startAtSetup: false,
      );
      await tapTab(tester, 'Search');
      await tester.enterText(find.byType(TextField), 'mare');
      await tester.pumpAndSettle();
      expect(find.text('Artists'), findsOneWidget);
      await tapText(tester, 'Soft Tides');
      await tapText(tester, 'Maré Sol');
      expect(find.textContaining('Maré Sol makes mellow R&B'), findsOneWidget);
      await tapText(tester, 'Follow artist');
      expect(find.text('Following'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Tracklist'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'mare',
      );
      await tester.tap(find.widgetWithText(ListTile, 'Artist'));
      await tester.pumpAndSettle();
      expect(find.text('Following'), findsOneWidget);
      await tapTab(tester, 'Home');
      expect(find.text('FROM YOUR PICKS'), findsOneWidget);
      expect(find.text('Soft Tides'), findsOneWidget);
    },
  );

  testWidgets('Library filters followed artists and reflects unfollowing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.listening.v1':
          '{"artists":["Nova Lane","Maré Sol","Orchard Vale"],"podcasts":[]}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
    );
    await tapTab(tester, 'Library');
    expect(find.text('3 followed'), findsOneWidget);
    await tapText(tester, 'Artists');
    expect(
      tester.getTopLeft(find.text('Orchard Vale')).dy,
      lessThan(tester.getTopLeft(find.text('Nova Lane')).dy),
    );
    await tapText(tester, 'Recently added');
    await tapText(tester, 'Alphabetical');
    expect(
      tester.getTopLeft(find.text('Maré Sol')).dy,
      lessThan(tester.getTopLeft(find.text('Nova Lane')).dy),
    );
    await tester.enterText(find.byType(TextField), 'mare');
    await tester.pumpAndSettle();
    expect(find.text('1 of 3 artists'), findsOneWidget);
    await tapText(tester, 'Maré Sol');
    expect(find.text('Following'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3 artists'), findsOneWidget);
    expect(find.text('Alphabetical'), findsOneWidget);
    await tapText(tester, 'Maré Sol');
    await tapText(tester, 'Following');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2 artists'), findsOneWidget);
    expect(find.text('No artists match your search.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear artist search'));
    await tester.pumpAndSettle();
    expect(find.text('Nova Lane'), findsOneWidget);
    expect(find.text('Orchard Vale'), findsOneWidget);
  });

  testWidgets('Library opens followed podcasts and links back to discovery', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.listening.v1': '{"artists":[],"podcasts":["Deep Cut"]}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
    );
    await tapTab(tester, 'Library');
    await tapText(tester, 'Podcasts');
    final input = find.byType(TextField);
    await tester.enterText(input, 'deep');
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 podcast'), findsOneWidget);
    await tapText(tester, 'Deep Cut');
    expect(find.text('Following'), findsOneWidget);
    await tapText(tester, 'The sound of an empty room');
    expect(find.text('Show notes'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text, 'deep');
    await tapText(tester, 'Deep Cut');
    await tapText(tester, 'Following');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('No followed podcasts yet'), findsOneWidget);
    await tapText(tester, 'New episodes');
    expect(find.text('No episodes yet'), findsOneWidget);
    await tapText(tester, 'Find podcasts');
    expect(find.text('Discover podcasts'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Podcasts'))
          .selected,
      isTrue,
    );
    expect(find.text('Start listening'), findsNothing);
  });

  testWidgets(
    'New episodes lists followed shows newest first and keeps its back path',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
        'sidewave.listening.v1':
            '{"artists":[],"podcasts":["The Quiet Hour","Deep Cut"]}',
      });
      await launch(
        tester,
        store: LocalStore(await SharedPreferences.getInstance()),
        size: const Size(320, 568),
        startAtSetup: false,
      );
      await tapTab(tester, 'Library');
      await tapText(tester, 'Podcasts');
      final input = find.byType(TextField);
      await tester.enterText(input, 'quiet');
      await tester.pumpAndSettle();
      await tapText(tester, 'New episodes');
      final newest = find.text('The sound of an empty room');
      final nextNewest = find.text('When the library opens late');
      expect(
        tester.getTopLeft(newest).dy,
        lessThan(tester.getTopLeft(nextNewest).dy),
      );
      expect(find.text('Nov 26, 2026'), findsOneWidget);
      expect(find.text('A map made of echoes'), findsNothing);
      await tapText(tester, 'The sound of an empty room');
      final detail = find.byType(PodcastEpisodePage);
      expect(
        tester.widget<PodcastEpisodePage>(detail).episodeId,
        'the-sound-of-an-empty-room',
      );
      await tapText(tester, 'Deep Cut');
      expect(find.text('Following'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(detail, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('A chorus on the last train').hitTestable(),
        180,
        scrollable: find.descendant(
          of: find.byType(PodcastEpisodePage),
          matching: find.byType(Scrollable),
        ),
      );
      await tapText(tester, 'A chorus on the last train');
      expect(
        tester.widget<PodcastEpisodePage>(detail).episodeId,
        'a-chorus-on-the-last-train',
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('New episodes'), findsOneWidget);
      expect(nextNewest, findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, 'quiet');
    },
  );

  testWidgets('bookmarked episodes survive restart and can be removed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    final preferences = await SharedPreferences.getInstance();
    final store = LocalStore(preferences);
    await launch(tester, store: store, startAtSetup: false);
    await tapTab(tester, 'Library');
    await tapText(tester, 'Podcasts');
    await tapText(tester, 'Saved episodes');
    expect(find.text('No saved episodes yet'), findsOneWidget);
    await tapText(tester, 'Find podcasts');
    await tapText(tester, 'Deep Cut');
    await tapText(tester, 'The sound of an empty room');
    await tapText(tester, 'Save episode');
    expect(find.text('Saved'), findsOneWidget);

    final router = GoRouter.of(tester.element(find.byType(PodcastEpisodePage)));
    router.go('/home/podcast/the-quiet-hour/episode/the-repair-counter');
    await tester.pumpAndSettle();
    await tapText(tester, 'Save episode');
    await store.flush();
    await preferences.reload();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await launch(
      tester,
      store: LocalStore(preferences),
      startAtSetup: false,
      size: const Size(320, 568),
    );
    await tapTab(tester, 'Library');
    await tapText(tester, 'Podcasts');
    await tapText(tester, 'Saved episodes');
    final lastSaved = find.text('The repair counter');
    final firstSaved = find.text('The sound of an empty room');
    expect(
      tester.getTopLeft(lastSaved).dy,
      lessThan(tester.getTopLeft(firstSaved).dy),
    );
    await tapText(tester, 'The repair counter');
    await tapText(tester, 'Saved');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(lastSaved, findsNothing);
    expect(firstSaved, findsOneWidget);
  });

  testWidgets('Recently played groups music by date and returns from releases', (
    tester,
  ) async {
    final playedNow = DateTime.now().toUtc();
    final older = playedNow.subtract(const Duration(days: 3));
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.history.v1':
          '[{"releaseId":"glass-hours","playedAt":"${playedNow.toIso8601String()}"},'
          '{"releaseId":"violet-skies","playedAt":"${older.toIso8601String()}"}]',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
    );
    await tapTab(tester, 'Library');
    await tester.tap(find.byTooltip('Recently played'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Violet Skies'), findsOneWidget);
    await tapText(tester, 'Glass Hours');
    expect(find.byType(ReleasePage), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryPage), findsOneWidget);
  });

  testWidgets(
    'Search genre pages only show matching releases and preserve Back',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
      });
      await launch(
        tester,
        store: LocalStore(await SharedPreferences.getInstance()),
        startAtSetup: false,
        size: const Size(320, 568),
      );
      await tapTab(tester, 'Search');
      expect(find.text('Browse genres'), findsOneWidget);
      await tapText(tester, 'R&B');
      expect(find.text('Releases'), findsOneWidget);
      expect(find.text('Glass Hours'), findsNothing);
      await tapText(tester, 'Soft Tides');
      expect(find.byType(ReleasePage), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Soft Tides'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(SearchPage), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 370));
      await tester.pumpAndSettle();
      expect(find.text('Browse genres'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'glass');
      await tester.pumpAndSettle();
      expect(find.text('Browse genres'), findsNothing);
      expect(find.text('Glass Hours'), findsOneWidget);
    },
  );

  testWidgets(
    'Podcast discovery keeps its search and topic after viewing a show',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
      });
      await launch(
        tester,
        store: LocalStore(await SharedPreferences.getInstance()),
        startAtSetup: false,
        size: const Size(320, 568),
      );
      await tapTab(tester, 'Search');
      await tapText(tester, 'Browse podcasts');
      await tapText(tester, 'Music');
      expect(find.text('The Quiet Hour'), findsNothing);
      await tester.enterText(find.byType(TextField), 'mira');
      await tester.pumpAndSettle();
      expect(find.text('No podcasts match your search.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'lena');
      await tester.pumpAndSettle();
      await tapText(tester, 'Deep Cut');
      await tapText(tester, 'The sound of an empty room');
      expect(find.byType(PodcastEpisodePage), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'lena',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Music'))
            .selected,
        isTrue,
      );
      expect(find.text('Deep Cut'), findsOneWidget);
    },
  );

  testWidgets(
    'Similar shows links to recommendations and keeps its tab on Back',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
      });
      await launch(
        tester,
        store: LocalStore(await SharedPreferences.getInstance()),
        startAtSetup: false,
      );
      await tapText(tester, 'Podcasts');
      await tapText(tester, 'Deep Cut');
      await tapText(tester, 'Similar shows');
      expect(find.text('The Long Edit'), findsOneWidget);
      expect(find.text('The sound of an empty room'), findsNothing);
      await tapText(tester, 'Off Script');
      expect(find.text('Remy Flores'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Lena Vale'), findsOneWidget);
      expect(find.text('The Long Edit'), findsOneWidget);
    },
  );

  testWidgets('Following filters followed content and keeps its place on Back', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.listening.v1':
          '{"artists":["Nova Lane"],"podcasts":["The Quiet Hour","Deep Cut"]}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
      size: const Size(320, 568),
    );
    await tester.tap(find.byTooltip('Following'));
    await tester.pumpAndSettle();
    expect(find.text('Violet Skies'), findsOneWidget);
    expect(find.text('Glass Hours'), findsNothing);
    await tapText(tester, 'Podcasts');
    expect(find.text('Music releases'), findsNothing);
    final newest = find.text('The sound of an empty room');
    final next = find.text('When the library opens late');
    expect(tester.getTopLeft(newest).dy, lessThan(tester.getTopLeft(next).dy));
    expect(find.text('A chorus on the last train'), findsNothing);
    await tapText(tester, 'The sound of an empty room');
    expect(find.byType(PodcastEpisodePage), findsOneWidget);
    await tapText(tester, 'Deep Cut');
    await tapText(tester, 'Following');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
    expect(newest, findsNothing);
    expect(next, findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Podcasts'))
          .selected,
      isTrue,
    );
  });

  testWidgets('Release share copies details and keeps the release open', (
    tester,
  ) async {
    const details = 'Glass Hours — Violet Relay\nSingle · Electronic';
    String? clipboard;
    var denyCopy = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          if (denyCopy) throw PlatformException(code: 'unavailable');
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
      size: const Size(320, 568),
    );
    await tapTab(tester, 'Search');
    await tester.enterText(find.byType(TextField), 'glass');
    await tester.pumpAndSettle();
    await tapText(tester, 'Glass Hours');
    await tester.tap(find.byTooltip('Share release'));
    await tester.pumpAndSettle();
    expect(find.text('Share release'), findsOneWidget);
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('Violet Relay')),
      findsOneWidget,
    );
    await tapText(tester, 'Copy details');
    expect(clipboard, details);
    expect(find.text('Details copied'), findsOneWidget);
    denyCopy = true;
    await tapText(tester, 'Copy details');
    expect(find.text('Select the text below to copy it.'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    await tester.tap(find.byTooltip('Close share sheet'));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(find.byType(ReleasePage), findsOneWidget);
  });

  testWidgets('Episode share copies the episode details from a feed', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.listening.v1': '{"artists":[],"podcasts":["Deep Cut"]}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      startAtSetup: false,
      size: const Size(320, 568),
    );
    await tapTab(tester, 'Library');
    await tapText(tester, 'Podcasts');
    await tapText(tester, 'New episodes');
    await tapText(tester, 'The sound of an empty room');
    await tester.tap(find.byTooltip('Share episode'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('Deep Cut')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('Nov 26, 2026')),
      findsOneWidget,
    );
    await tapText(tester, 'Copy details');
    expect(
      copied,
      'The sound of an empty room — Deep Cut\nPodcast episode · Nov 26, 2026',
    );
    expect(find.text('Details copied'), findsOneWidget);
    await tester.tap(find.byTooltip('Close share sheet'));
    await tester.pumpAndSettle();
    expect(find.byType(PodcastEpisodePage), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('New episodes'), findsOneWidget);
  });

  testWidgets(
    'Preview queue shows the next samples and keeps the player in sync',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'sidewave.profile.v1': '{"onboarded":true}',
      });
      await launch(
        tester,
        store: LocalStore(await SharedPreferences.getInstance()),
        player: _QueueTestPlayer.new,
        startAtSetup: false,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(MiniPreviewBar),
          matching: find.text('Glass Hours'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Preview queue'));
      await tester.pumpAndSettle();
      expect(find.byType(PreviewQueuePage), findsOneWidget);
      expect(find.text('Violet Relay · Paused'), findsOneWidget);
      expect(find.text('Up next'), findsOneWidget);
      // The queue now opens at the lower stop. Reveal later items before checking them.
      await tester.tap(find.bySemanticsLabel('Expand queue'));
      await tester.pumpAndSettle();
      expect(find.text('Earlier in queue'), findsOneWidget);
      await tester.tap(find.byTooltip('Play sample'));
      await tester.pumpAndSettle();
      expect(find.text('Violet Relay · Playing'), findsOneWidget);
      await tapText(tester, 'Blue Hour');
      expect(find.byType(NowPlayingPage), findsOneWidget);
      expect(find.text('Blue Hour'), findsOneWidget);
      await tester.tap(find.byTooltip('Preview queue'));
      await tester.pumpAndSettle();
      expect(find.text('You’re at the end of the queue.'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Blue Hour'), findsOneWidget);
    },
  );

  testWidgets('Sleep timer pauses playback at expiry and can be canceled', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      player: _QueueTestPlayer.new,
      size: const Size(320, 568),
      startAtSetup: false,
    );
    final mini = find.byType(MiniPreviewBar);
    GoRouter.of(tester.element(mini)).go(PreviewQueuePage.path);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sleep timer'));
    await tester.pumpAndSettle();
    expect(find.byType(SleepTimerPage), findsOneWidget);
    await tapText(tester, '5 min');
    await tapText(tester, 'Start timer');
    expect(find.text('Remaining'), findsOneWidget);
    expect(find.text('Cancel timer'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play sample'));
    await tester.pumpAndSettle();
    expect(find.text('Violet Relay · Playing'), findsOneWidget);
    expect(find.byTooltip('Sleep timer active'), findsOneWidget);
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.text('Violet Relay · Paused'), findsOneWidget);
    expect(find.byTooltip('Sleep timer'), findsOneWidget);

    await tester.tap(find.byTooltip('Play sample'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sleep timer'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Start timer');
    await tapText(tester, 'Cancel timer');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 15));
    expect(find.text('Violet Relay · Playing'), findsOneWidget);
  });

  testWidgets('Queue editor keeps drafts separate and saves playback order', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    final preferences = await SharedPreferences.getInstance();
    final store = LocalStore(preferences);
    await launch(
      tester,
      store: store,
      player: _QueueTestPlayer.new,
      startAtSetup: false,
    );
    GoRouter.of(tester.element(find.byType(MiniPreviewBar))).go('/now-playing');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Preview queue'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit queue'));
    await tester.pumpAndSettle();
    expect(find.byType(EditQueuePage), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save order');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    final night = find.text('Night Service');
    final soft = find.text('Soft Tides');
    await tester.tap(find.byTooltip('Move Night Service up'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(night).dy, lessThan(tester.getTopLeft(soft).dy));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit queue'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(soft).dy, lessThan(tester.getTopLeft(night).dy));
    final handle = find.descendant(
      of: find.byKey(const ValueKey('night-service')),
      matching: find.byIcon(Icons.drag_handle_rounded),
    );
    await tester.timedDrag(
      handle,
      const Offset(0, -70),
      const Duration(milliseconds: 420),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(night).dy, lessThan(tester.getTopLeft(soft).dy));
    await tapText(tester, 'Save order');
    expect(find.byType(PreviewQueuePage), findsOneWidget);
    expect(tester.getTopLeft(night).dy, lessThan(tester.getTopLeft(soft).dy));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next sample'));
    await tester.pumpAndSettle();
    expect(find.text('Night Service'), findsOneWidget);

    await store.flush();
    await preferences.reload();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await launch(
      tester,
      store: LocalStore(preferences),
      player: _QueueTestPlayer.new,
      startAtSetup: false,
    );
    GoRouter.of(tester.element(find.byType(MiniPreviewBar)))
        .go(PreviewQueuePage.path);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(night).dy, lessThan(tester.getTopLeft(soft).dy));
  });

  testWidgets('Playback speed preserves the selected sample on return', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    await launch(
      tester,
      store: LocalStore(await SharedPreferences.getInstance()),
      player: _QueueTestPlayer.new,
      size: const Size(320, 568),
      startAtSetup: false,
    );
    GoRouter.of(tester.element(find.byType(MiniPreviewBar))).go('/now-playing');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '1×'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaybackSpeedPage), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(6));
    final faster = find.widgetWithText(ChoiceChip, '1.5×');
    await tester.tap(faster);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(faster).selected, isTrue);
    await tester.tap(find.byTooltip('Play sample'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pause sample'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Glass Hours'), findsOneWidget);
    expect(find.text('1.5×'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '1.5×'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Reset to 1×');
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1×')).selected,
      isTrue,
    );
  });

  testWidgets('Home filters the feed and follows podcasts', (tester) async {
    await launch(tester);
    await tapText(tester, 'Skip for now');
    await tapText(tester, 'Go to Home');
    expect(find.text('Start listening'), findsOneWidget);
    await tapText(tester, 'Podcasts');
    expect(find.text('Start listening'), findsNothing);
    expect(find.text('Discover podcasts'), findsOneWidget);
    await tapText(tester, 'Deep Cut');
    expect(find.text('Lena Vale'), findsOneWidget);
    expect(find.text('The sound of an empty room'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'last train');
    await tester.pumpAndSettle();
    expect(find.text('The sound of an empty room'), findsNothing);
    await tester.tap(
      find.byTooltip('Expand notes for A chorus on the last train'),
    );
    await tester.pumpAndSettle();
    final episodeNotes = find.textContaining('rhythm of its doors');
    expect(tester.widget<Text>(episodeNotes).maxLines, isNull);
    await tapText(tester, 'A chorus on the last train');
    expect(find.text('Show notes'), findsOneWidget);
    expect(
      find.textContaining('Rowan brings in the rough piano take'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('The sound of an empty room'),
      180,
      scrollable: find.descendant(
        of: find.byType(PodcastEpisodePage),
        matching: find.byType(Scrollable),
      ),
    );
    await tapText(tester, 'The sound of an empty room');
    expect(
      find.textContaining('Niko plays the original room recording'),
      findsOneWidget,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'last train',
    );
    expect(tester.widget<Text>(episodeNotes).maxLines, isNull);
    await tester.enterText(find.byType(TextField), 'unmatched');
    await tester.pumpAndSettle();
    expect(find.text('No episodes match your search.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear episode search'));
    await tester.pumpAndSettle();
    await tapText(tester, 'About');
    expect(find.textContaining('Lena Vale asks musicians'), findsOneWidget);
    await tapText(tester, 'Follow show');
    expect(find.text('Following'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Your shows'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Music'));
    await tester.pumpAndSettle();
    expect(find.text('Your shows'), findsNothing);
    expect(find.text('Start listening'), findsOneWidget);
  });
  testWidgets('onboarding, profile settings, and Library survive restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = LocalStore(preferences);
    await launch(tester, store: store, startAtSetup: false);
    await tapText(tester, 'Get started');
    expect(find.text('A quick tour'), findsOneWidget);
    await tapText(tester, 'Continue');
    await tapText(tester, 'Continue');
    expect(find.text('Enter a display name.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Sam');
    await tapText(tester, 'Continue');
    await tapText(tester, 'Nova Lane');
    await tapText(tester, 'Orchard Vale');
    await tapText(tester, 'Saint Static');
    await tapText(tester, 'Choose podcasts');
    await tapText(tester, 'Deep Cut');
    await tapText(tester, 'Finish setup');
    await tapText(tester, 'Go to Home');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
    await tapText(tester, 'Edit profile');
    await tester.enterText(find.byType(TextFormField), 'Sam Lee');
    await tapText(tester, 'Save profile');
    await tapText(tester, 'Reduce motion');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Search');
    await tester.enterText(find.byType(TextField), 'glass');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save Glass Hours to library'));
    await tester.pumpAndSettle();

    await store.flush();
    await preferences.reload();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await launch(tester, store: LocalStore(preferences), startAtSetup: false);
    expect(find.text('FROM YOUR PICKS'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sam Lee'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, 'Podcasts');
    expect(find.text('Your shows'), findsOneWidget);
    await tapTab(tester, 'Library');
    expect(find.text('Glass Hours'), findsOneWidget);
  });

  testWidgets('a playlist can be edited and survives restart', (tester) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
      'sidewave.saved.v1': '["glass-hours"]',
    });
    final preferences = await SharedPreferences.getInstance();
    final store = LocalStore(preferences);
    const size = Size(320, 568);
    await launch(tester, store: store, size: size, startAtSetup: false);
    await tapTab(tester, 'Library');
    await tapText(tester, 'New playlist');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a playlist name.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Late night');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();
    expect(find.text('Add releases to start listening.'), findsOneWidget);
    await tapText(tester, 'Add samples');
    await tapText(tester, 'Violet Skies');
    await tapText(tester, 'Glass Hours');
    await tapText(tester, 'Add 2 samples');
    expect(find.text('2 samples'), findsOneWidget);
    expect(find.byTooltip('Play Violet Skies'), findsOneWidget);

    await tester.drag(
      find.descendant(
        of: find.byType(PlaylistPage),
        matching: find.byType(ListView),
      ),
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Glass Hours options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Remove from playlist');
    expect(find.text('1 sample'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Playlist options'));
    await tester.tap(find.byTooltip('Playlist options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Rename playlist');
    await tester.enterText(find.byType(TextFormField), 'Night drive');
    await tapText(tester, 'Save');

    await store.flush();
    await preferences.reload();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await launch(
      tester,
      store: LocalStore(preferences),
      size: size,
      startAtSetup: false,
    );
    await tapTab(tester, 'Library');
    await tapText(tester, 'Night drive');
    expect(find.text('1 sample'), findsOneWidget);
    await tester.tap(find.byTooltip('Playlist options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete playlist');
    await tapText(tester, 'Cancel');
    expect(find.text('Night drive'), findsOneWidget);
    await tester.tap(find.byTooltip('Playlist options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete playlist');
    await tapText(tester, 'Delete');
    expect(find.text('Night drive'), findsNothing);
    expect(find.text('Glass Hours'), findsOneWidget);
  });
}
