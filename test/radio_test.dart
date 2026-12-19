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

import 'package:sidewave/features/home/radio.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/search/search_engine.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText, launch;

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
  final now = DateTime(2027, 1, 3, 23, 55);
  RadioLibrary radio({
    DateTime? date,
    Taste taste = const Taste(),
    Set<String> hidden = const {},
    Set<String> saved = const {},
    Set<String> artists = const {},
    List<ListeningEntry> plays = const [],
    List<ListeningEntry> history = const [],
    List<Release> tracks = catalog,
  }) => RadioLibrary(
    date: date ?? now,
    tracks: tracks,
    taste: taste,
    hidden: hidden,
    saved: saved,
    artists: artists,
    plays: plays,
    history: history,
  );
  test('Monday rollover uses local calendar days even across New Year', () {
    final sunday = radio();
    expect(sunday.week, '2026-12-28');
    expect(sunday.weekly.tracks.toSet(), hasLength(5));
    expect(
      radio(date: DateTime(2026, 12, 28)).weekly.tracks,
      sunday.weekly.tracks,
    );
    final next = radio(date: DateTime(2027, 1, 4));
    expect(next.week, '2027-01-04');
    expect(next.weekly.source, isNot(sunday.weekly.source));
    expect(radio(tracks: []).weekly.tracks, isEmpty);
    expect(radio(tracks: [catalog.first, catalog.first]).weekly.tracks, [
      catalog.first,
    ]);
  });
  test('Replay keeps weekly order, hidden songs are backfilled, expiry discards it', () {
    final list = radio().weekly.tracks;
    final taste = Taste(weekly: (week: weekKey(now), ids: ids(list)));
    final f = radio(taste: taste, saved: {list.last.id});
    expect(f.weekly.tracks, list);
    final hidden = radio(taste: taste, hidden: {list.first.id});
    expect(hidden.weekly.tracks.take(4), list.skip(1));
    expect(hidden.weekly.tracks, hasLength(5));
    expect(hidden.weekly.tracks, isNot(contains(list.first)));
    expect(
      radio(date: DateTime(2027, 1, 4), taste: taste).weekly.tracks,
      isNot(list),
    );
  });
  test('Play log weights recent songs once and ignores stale, hidden and future entries', () {
    ListeningEntry play(int index, int days, [int micros = 0]) => (
      releaseId: catalog[index].id,
      playedAt: now.subtract(Duration(days: days, microseconds: micros)),
    );
    final plays = [
      play(0, 0),
      play(0, 0),
      play(1, 7),
      play(2, 27),
      play(3, 28),
      play(4, -1),
      for (int i = 0; i < 9; i++) play(5, 0, i),
      play(6, 0),
    ];
    final history = [play(0, 0, 100), play(7, 2)];
    final library = radio(
      plays: plays,
      history: history,
      hidden: {catalog[6].id},
    );
    expect(library.recent, {
      'violet-skies': 8,
      'the-long-way': 5,
      'glass-hours': 2,
      'open-window': 32,
      'blue-hour': 8,
    });
    expect(library.ranked.first.id, 'open-window');
    expect(
      radio(
        plays: plays,
        history: history,
        taste: const Taste(history: false),
      ).ranked,
      radio().ranked,
    );
  });
  test(
    'Feedback overrides familiarity and refines related moods and artists',
    () {
      const saved = {'violet-skies'};
      const artists = {'Orchard Vale'};
      final familiar = radio(
        saved: saved,
        artists: artists,
        taste: const Taste(balance: Balance.familiar),
      );
      expect(ids(familiar.ranked.take(2)).toSet(), {
        'violet-skies',
        'the-long-way',
      });
      expect(familiar.suggestedArtists, isNot(contains(catalog[1])));
      final fresh = radio(
        saved: saved,
        artists: artists,
        taste: const Taste(balance: Balance.fresh),
      );
      expect(
        fresh.ranked.take(4).toSet().intersection({catalog[0], catalog[1]}),
        isEmpty,
      );
      final result = radio(
        saved: saved,
        taste: const Taste(
          feedback: {'night-service': Vote.more, 'violet-skies': Vote.less},
        ),
      );
      expect(result.ranked.first.id, 'night-service');
      expect(result.ranked.last.id, 'violet-skies');
      expect(result.moods.first, Mood.energy);
      expect(result.weekly.tracks.first.id, 'night-service');
      expect(result.genres.first, 'Hip-hop');
      expect(result.weekly.tracks, isNot(contains(catalog.first)));
    },
  );
  test(
    'Station anchors, mood limits, order rotation and unavailable seeds',
    () {
      final f = radio(hidden: {'blue-hour'});
      for (final kind in [
        StationKind.artist,
        StationKind.song,
        StationKind.genre,
      ]) {
        final key = kind == StationKind.genre ? 'Electronic' : 'glass-hours';
        final a = f.build(kind, key);
        final b = f.build(kind, key, 1);
        expect(a.tracks.first, catalog[2]);
        expect(b.tracks.first, catalog[2]);
        expect(a.tracks.toSet(), hasLength(6));
        expect(a.source, isNot(b.source));
        expect(a.tracks, isNot(contains(catalog.last)));
        expect(f.build(kind, 'missing').tracks, isEmpty);
      }
      expect(f.build(StationKind.mood, 'focus').tracks.toSet(), {
        catalog[2],
        catalog[5],
      });
      expect(f.build(StationKind.mood, 'missing').tracks, isEmpty);
      expect(f.build(StationKind.song, 'blue-hour').tracks, isEmpty);
    },
  );
  test('Listener document restores only the owner, updates clear the pin and reset clears votes', () {
    ProviderContainer container(AccountStore store) {
      final c = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          localDayProvider.overrideWithValue(now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    final store = AccountStore({}, 'A', () {});
    final c = container(store);
    final control = c.read(tasteProvider.notifier);
    control.adjust(history: false, balance: Balance.fresh);
    control.respond('night-service', Vote.more);
    control.pin(c.read(radioProvider).weekly);
    final copy = container(AccountStore(store.document(), 'A', () {}));
    expect(copy.read(tasteProvider).toJson(), c.read(tasteProvider).toJson());
    expect(copy.read(tasteProvider).weekly!.ids.first, 'night-service');
    final other = container(AccountStore({}, 'B', () {}));
    expect(other.read(tasteProvider).toJson(), const Taste().toJson());
    control.respond('night-service', Vote.less);
    expect(c.read(tasteProvider).weekly, isNull);
    control.reset();
    expect(c.read(tasteProvider).toJson(), const Taste().toJson());
  });
  Future<void> tip(WidgetTester t, String title) async {
    final button = find.byTooltip(title).first;
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pumpAndSettle();
  }

  testWidgets('Home to weekly playback, pause, queue and playlist order', (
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
    final c = ProviderScope.containerOf(t.element(find.byType(NavigationBar)));
    await tapText(t, 'Discover Weekly & radio');
    await tapText(t, 'Discover Weekly');
    final order = c.read(tasteProvider).weekly!.ids;
    await tip(t, 'Play station');
    expect(ids(c.read(previewQueueOrderProvider)), order);
    expect(c.read(previewPlayerProvider)?.release.id, order.first);
    await tip(t, 'Pause station');
    expect(c.read(previewPlayerProvider)?.status, PreviewStatus.paused);
    await tip(t, 'Save as playlist');
    expect(c.read(playlistsProvider).first.releaseIds, order);
    expect(c.read(playlistsProvider).first.name, 'Discover Weekly');
  });
  testWidgets('Feedback, undo, hide, preferences and restore from radio', (
    t,
  ) async {
    await openScreen(
      t,
      '/home/for-you/song?seed=violet-skies',
      size: const Size(393, 852),
    );
    final ctx = t.element(find.byType(NavigationBar));
    final router = GoRouter.of(ctx);
    final c = ProviderScope.containerOf(ctx);
    await tip(t, 'Recommendations for Violet Skies');
    await tapText(t, 'More like this');
    expect(c.read(tasteProvider).feedback, {'violet-skies': Vote.more});
    await tapText(t, 'Undo');
    expect(c.read(tasteProvider).feedback, isEmpty);
    await tip(t, 'New selection');
    await tip(t, 'Recommendations for Violet Skies');
    await tapText(t, 'Hide recommendation');
    expect(c.read(hiddenRecommendationsProvider), contains('violet-skies'));
    router.go('/home/for-you/tune');
    await t.pumpAndSettle();
    await tapText(t, 'More discovery');
    await tapText(t, 'Use listening history');
    expect(c.read(tasteProvider).balance, Balance.fresh);
    expect(c.read(tasteProvider).history, isFalse);
    await tip(t, 'Hidden recommendations');
    await tip(t, 'Restore Violet Skies');
    expect(c.read(hiddenRecommendationsProvider), isEmpty);
  });
}
