import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/catalog/music_catalog.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';
import 'package:sidewave/features/search/recent_searches.dart';
import 'package:sidewave/features/search/search_activity.dart';
import 'package:sidewave/features/search/search_engine.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText, launch;

class _Player extends PreviewPlayer {
  @override
  AudioPreview? build() => null;
  @override
  Stream<Duration> get positions => const Stream.empty();
  @override
  Future<void> start(Release release) async {
    state = (release: release, status: PreviewStatus.playing);
  }

  @override
  Future<void> pause() async {
    state = (release: state!.release, status: PreviewStatus.paused);
  }
}

void main() {
  SearchResults run(
    String q, {
    List<Release> order = const [],
    Set<String>? remote,
  }) => searchCatalog(
    text: q,
    music: MusicCatalog.bundled,
    preferred: order,
    visibleIds: remote,
    library: [
      (id: 'abc', name: 'Spring mornings', releaseIds: ['glass-hours']),
    ],
  );
  test(
    'multi-word, accent-insensitive matching and predictive completions',
    () {
      expect(run(' SOl   mare ').tracks.single.id, 'soft-tides');
      expect(run('SOL mare').artists.single.name, 'Maré Sol');
      expect(run('maRe').suggestions, contains('Maré Sol'));
      expect(run('gla').suggestions, ['Glass Hours']);
      expect(run('spring').playlists.single.id, 'abc');
      expect(run('vale lena').episodes, hasLength(3));
      expect(run('unknown').total, 0);
      expect(run('%').tracks, isEmpty);
    },
  );
  test(
    'relevance precedes affinity and single releases appear only once on All',
    () {
      expect(
        run('violet', order: [catalog[2]]).tracks.first.id,
        'violet-skies',
      );
      expect(run('hour', order: [catalog.last]).tracks.first.id, 'blue-hour');
      expect(run('hour', order: [catalog[2]]).tracks.first.id, 'glass-hours');
      final result = run('glass');
      expect(result.total, 1);
      expect(result.counts['Albums'], 1);
      expect(result.distinctAlbums, isEmpty);
      expect(run('glass', remote: {}).total, 0);
    },
  );
  test('album tracks group by ID and sort by disc order', () {
    TrackMedia sample(int n) => (
      audio: Uri.parse('https://example.test/$n'),
      albumId: 'new',
      album: 'Night Train',
      kind: 'EP',
      duration: const Duration(seconds: 6),
      trackNumber: n,
    );
    final music = MusicCatalog(catalog.take(2).toList(), [], {
      catalog.first.id: sample(2),
      catalog[1].id: sample(1),
    });
    final results = searchCatalog(text: 'train', music: music);
    expect(results.distinctAlbums.single.tracks, [catalog[1], catalog[0]]);
    expect(results.tracks, hasLength(2));
    expect(results.episodes.single.episode.id, 'a-chorus-on-the-last-train');
    expect(results.total, 4);
  });
  test('history pause, consent, clear and isolation between listeners', () {
    final store = AccountStore({}, 'A', () {});
    ProviderContainer scope(LocalStore store) {
      final c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      return c;
    }

    final a = scope(store);
    final history = a.read(recentSearchesProvider.notifier);
    final activity = a.read(searchActivityProvider.notifier);
    activity.selected('glass-hours');
    expect(a.read(searchActivityProvider).picks, isEmpty);
    activity.enable(true);
    history.remember('private query');
    activity.selected('unlisted');
    activity.selected('soft-tides');
    activity.selected('soft-tides');
    expect(a.read(searchActivityProvider).picks.single.id, 'soft-tides');
    expect(store.document().toString(), isNot(contains('private query')));
    a.read(pauseSearchProvider.notifier).setPaused(true);
    history.remember('ignored');
    activity.selected('glass-hours');
    expect(a.read(recentSearchesProvider), ['private query']);
    final restored = scope(AccountStore(store.document(), 'A', () {}));
    expect(restored.read(pauseSearchProvider), isTrue);
    expect(restored.read(searchActivityProvider).picks.single.id, 'soft-tides');
    final guest = scope(LocalStore(null));
    guest.read(searchActivityProvider.notifier).enable(true);
    expect(guest.read(searchActivityProvider).enabled, isFalse);
    history.clear();
    expect(a.read(searchActivityProvider).picks, isEmpty);
    a.read(pauseSearchProvider.notifier).setPaused(false);
    activity.selected('violet-skies');
    activity.enable(false);
    expect(a.read(searchActivityProvider).picks, isEmpty);
  });
  testWidgets('complete a query, switch to albums, preserve results on Back', (
    t,
  ) async {
    await openScreen(t, '/search', size: const Size(393, 852));
    expect(find.text('Suggested searches'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'gla');
    await t.pumpAndSettle();
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await t.tap(find.bySemanticsLabel('Search for Glass Hours'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byType(TextField)).controller?.text,
      'Glass Hours',
    );
    expect(find.text('Top result'), findsOneWidget);
    await tapText(t, 'Albums (1)');
    await t.tap(find.widgetWithText(ListTile, 'Glass Hours'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Play Glass Hours'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Albums'), findsOneWidget);
    await tapText(t, 'Tracks (1)');
    expect(find.text('Tracks'), findsOneWidget);
  });
  testWidgets('mood queue plays only the matching tracks and can be copied', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'sidewave.profile.v1': '{"onboarded":true}',
    });
    await launch(
      t,
      store: LocalStore(await SharedPreferences.getInstance()),
      player: _Player.new,
      startAtSetup: false,
    );
    final ctx = t.element(find.byType(NavigationBar));
    final c = ProviderScope.containerOf(ctx);
    GoRouter.of(ctx).go('/search');
    await t.pumpAndSettle();
    await tapText(t, 'Focus');
    await t.tap(find.byTooltip('Play Focus'));
    await t.pumpAndSettle();
    final queue = c.read(previewQueueOrderProvider);
    expect(queue.source, 'mix:mood-focus');
    expect(queue.toList(), Mood.focus.tracks(catalog));
    expect(c.read(previewPlayerProvider)?.release.id, queue.first.id);
    await t.tap(find.byTooltip('Save as playlist'));
    await t.pumpAndSettle();
    expect(GoRouter.of(ctx).state.uri.path, startsWith('/library/playlist/'));
  });
  testWidgets(
    'a playlist result opens the listener playlist and returns to the query',
    (t) async {
      await openScreen(
        t,
        '/search',
        seed: {
          'sidewave.playlists.v1':
              '[{"id":"m","name":"Moon drive","releaseIds":["blue-hour"]}]',
        },
      );
      await t.enterText(find.byType(TextField), 'moon dri');
      await t.pumpAndSettle();
      await tapText(t, 'Playlists (1)');
      await tapText(t, 'Moon drive');
      expect(find.text('Blue Hour'), findsWidgets);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('moon dri'), findsOneWidget);
    },
  );
  testWidgets('paused guest history can resume without losing earlier terms', (
    t,
  ) async {
    await openScreen(
      t,
      '/search/recent',
      seed: {'sidewave.searches.v1': '["Jazz"]'},
    );
    final c = ProviderScope.containerOf(t.element(find.byType(NavigationBar)));
    await tapText(t, 'Pause search history');
    c.read(recentSearchesProvider.notifier).remember('glass');
    expect(c.read(recentSearchesProvider), ['Jazz']);
    await tapText(t, 'Pause search history');
    c.read(recentSearchesProvider.notifier).remember('glass');
    await t.pumpAndSettle();
    expect(find.text('glass'), findsOneWidget);
  });
  testWidgets(
    'compact results remain accessible at large text with keyboard open',
    (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.75;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openScreen(t, '/search');
      await t.showKeyboard(find.byType(TextField));
      t.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(t.view.resetViewInsets);
      await t.enterText(find.byType(TextField), 'gla');
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isTrue);
      expect(t.takeException(), isNull);
      await t.testTextInput.receiveAction(TextInputAction.search);
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      final save = find.byTooltip('Save Glass Hours to library');
      await t.ensureVisible(save);
      await t.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
    },
  );
}
