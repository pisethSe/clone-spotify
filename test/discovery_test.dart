import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/home/discovery.dart';
import 'package:sidewave/features/player/listening_history.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/preview_queue_order.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText, launch;

final today = DateTime(2026, 3, 8, 16);
Discovery mix({
  List<Release> tracks = catalog,
  DateTime? date,
  Set<String> artists = const {},
  Set<String> saved = const {},
  Set<String> hidden = const {},
  List<String> recent = const [],
  DailySnapshot? snapshot,
}) => recommend(
  date: date ?? today,
  tracks: tracks,
  artists: artists,
  saved: saved,
  hidden: hidden,
  snapshot: snapshot,
  history: [for (final id in recent) (releaseId: id, playedAt: today)],
);
List<String> ids(Iterable<Release> tracks) => tracks.map((t) => t.id).toList();

class _Player extends PreviewPlayer {
  @override
  AudioPreview? build() => null;
  @override
  Stream<Duration> get positions => const Stream.empty();
  @override
  Future<void> start(Release release) async {
    state = (release: release, status: PreviewStatus.playing);
    ref.read(listeningHistoryProvider.notifier).record(release.id);
  }

  @override
  Future<void> pause() async {
    state = (release: state!.release, status: PreviewStatus.paused);
  }
}

void main() {
  test(
    'A new listener gets a complete mix which rotates on the next local day',
    () {
      final cold = mix();
      expect(cold.day, '2026-03-08');
      expect(cold.daily.toSet(), hasLength(6));
      expect(cold.daily, mix(date: DateTime(2026, 3, 8, 23, 59)).daily);
      expect(cold.daily, isNot(mix(date: DateTime(2026, 3, 9)).daily));
      expect(cold.recent, isEmpty);
      expect(cold.home, catalog);
      expect(mix(tracks: []).daily, isEmpty);
      expect(mix(tracks: [catalog.first, catalog.first]).daily, [
        catalog.first,
      ]);
    },
  );
  test(
    'Saves, follows, recent plays and related genres affect order and reasons',
    () {
      final extra = (
        id: 'echo',
        title: 'Echo',
        artist: 'North',
        genre: catalog[2].genre,
        color: catalog[2].color,
      );
      final result = mix(
        tracks: [...catalog, extra],
        artists: {catalog.last.artist},
        saved: {'glass-hours'},
        recent: ['soft-tides', 'violet-skies'],
      );
      expect(ids(result.home.take(5)), [
        'blue-hour',
        'glass-hours',
        'soft-tides',
        'violet-skies',
        'echo',
      ]);
      expect(ids(result.daily.take(2)), ['blue-hour', 'echo']);
      expect(result.reasons['echo'], contains(extra.genre));
      expect(result.reasons['glass-hours'], contains('library'));
      expect(result.reasons['blue-hour'], contains('follow'));
      expect(result.reasons['soft-tides'], contains('recently'));
    },
  );
  test(
    'Pinned daily selection resists replay and stale tracks are backfilled',
    () {
      final original = mix();
      final snapshot = (day: original.day, ids: ids(original.daily));
      final replay = mix(recent: ids(catalog.reversed), snapshot: snapshot);
      expect(replay.daily, original.daily);
      expect(replay.source, original.source);
      final first = original.daily.first.id;
      final removed = original.daily[1].id;
      final edited = mix(
        snapshot: snapshot,
        hidden: {first},
        recent: [first, removed, 'bad', first],
        tracks: catalog.where((t) => t.id != removed).toList(),
      );
      expect(ids(edited.recent), [first]);
      expect(edited.source, isNot(original.source));
      expect(edited.daily.toSet(), hasLength(6));
      expect(ids(edited.daily), isNot(contains(first)));
      expect(ids(edited.daily), isNot(contains(removed)));
      expect(
        mix(date: DateTime(2026, 3, 9), snapshot: snapshot).daily,
        isNot(original.daily),
      );
      expect(mix(hidden: ids(catalog).toSet()).daily, isEmpty);
    },
  );
  test('Listener document can restore pinned tracks and hidden preferences privately', () {
    final a = AccountStore({}, 'A', () {});
    ProviderContainer container(LocalStore store) {
      final c = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          localDayProvider.overrideWithValue(today),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    final profile = container(a);
    profile.read(hiddenRecommendationsProvider.notifier).hide('glass-hours');
    final selection = profile.read(discoveryProvider);
    profile.read(dailySnapshotProvider.notifier).pin(selection);
    profile.read(listeningHistoryProvider.notifier).record('night-service');
    final restored = container(AccountStore(a.document(), 'A', () {}));
    expect(restored.read(discoveryProvider).daily, selection.daily);
    expect(restored.read(discoveryProvider).recent.first.id, 'night-service');
    expect(restored.read(hiddenRecommendationsProvider), {'glass-hours'});
    final other = container(AccountStore({}, 'B', () {}));
    expect(other.read(hiddenRecommendationsProvider), isEmpty);
    expect(other.read(dailySnapshotProvider), isNull);
  });
  testWidgets('Play Daily Mix, keep its order, save a copy and open history', (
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
    final before = c.read(discoveryProvider);
    expect(find.text('Recently played'), findsNothing);
    await t.tap(find.byTooltip('Play Daily Mix'));
    await t.pumpAndSettle();
    expect(c.read(previewQueueOrderProvider).source, before.source);
    expect(ids(c.read(previewQueueOrderProvider)), ids(before.daily));
    expect(c.read(discoveryProvider).recent.first, before.daily.first);
    expect(c.read(discoveryProvider).daily, before.daily);
    expect(
      find.byTooltip('Options for ${before.daily.first.title}'),
      findsNothing,
    );
    await t.tap(find.byTooltip('Pause Daily Mix'));
    await t.pumpAndSettle();
    expect(c.read(previewPlayerProvider)?.status, PreviewStatus.paused);
    await t.tap(
      find.bySemanticsLabel(
        'Replay ${before.daily.first.title} by ${before.daily.first.artist}',
      ),
    );
    await t.pumpAndSettle();
    expect(c.read(previewPlayerProvider)?.status, PreviewStatus.playing);
    await tapText(t, 'See all');
    expect(GoRouter.of(ctx).state.uri.path, '/library/history');
    GoRouter.of(ctx).go('/home');
    await t.pumpAndSettle();
    await tapText(t, 'MADE FOR YOU');
    final button = find.byTooltip('Save as playlist');
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(GoRouter.of(ctx).state.uri.path, startsWith('/library/playlist/'));
  });
  testWidgets('Hide, undo and restore do not remove saved tracks', (t) async {
    await openScreen(
      t,
      '/home',
      seed: {'sidewave.saved.v1': '["violet-skies"]'},
      size: const Size(393, 852),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(NavigationBar)));
    Future<void> hide() async {
      await t.tap(find.byTooltip('Options for Violet Skies'));
      await t.pumpAndSettle();
      await tapText(t, 'Hide recommendation');
      expect(c.read(hiddenRecommendationsProvider), contains('violet-skies'));
      expect(c.read(savedReleasesProvider), contains('violet-skies'));
      expect(find.byTooltip('Options for Violet Skies'), findsNothing);
    }

    await hide();
    await tapText(t, 'Undo');
    expect(c.read(hiddenRecommendationsProvider), isEmpty);
    await hide();
    await t.tap(find.byTooltip('Hidden recommendations'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Restore Violet Skies'));
    await t.pumpAndSettle();
    expect(c.read(hiddenRecommendationsProvider), isEmpty);
    expect(find.byTooltip('Options for Violet Skies'), findsOneWidget);
  });
  testWidgets(
    'Empty recommendations can be restored and Podcasts stays separate',
    (t) async {
      await openScreen(t, '/home');
      final c = ProviderScope.containerOf(
        t.element(find.byType(NavigationBar)),
      );
      for (final r in catalog) {
        c.read(hiddenRecommendationsProvider.notifier).hide(r.id);
      }
      await t.pumpAndSettle();
      expect(find.byTooltip('Play Daily Mix'), findsNothing);
      final router = GoRouter.of(t.element(find.byType(NavigationBar)));
      router.go('/home/daily');
      await t.pumpAndSettle();
      await tapText(t, 'Restore recommendations');
      expect(find.byTooltip('Play mix'), findsOneWidget);
      router.go('/home');
      await t.pumpAndSettle();
      expect(find.byTooltip('Play Daily Mix'), findsOneWidget);
      await tapText(t, 'Podcasts');
      expect(find.byTooltip('Play Daily Mix'), findsNothing);
    },
  );
}
