import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/artists/artist_hub.dart';
import 'package:sidewave/features/catalog/artist_catalog.dart';
import 'package:sidewave/features/catalog/music_catalog.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/onboarding/listening_preferences.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText;

class Memory extends LocalStore {
  Memory() : super(null);
  final rows = <String, Object>{};
  @override
  Object? read(String k) => rows[k];
  @override
  void write(String k, Object v) => rows[k] = v;
}

void main() {
  final today = DateTime(2026, 12, 17);
  final music = MusicCatalog.expanded;
  final a = artistCatalog.first;
  test(
    'Every artist has a single, a sequenced album and five playable picks',
    () {
      expect(music.tracks.length, 24);
      expect(music.verified.length, 6);
      for (final artist in artistCatalog) {
        final hub = ArtistHub(artist, music, [], today);
        expect(hub.albums.length, 2);
        expect(hub.albums.map((b) => b.tracks.length), [2, 1]);
        expect(
          hub.albums.first.tracks.map((t) => music.media[t.id]!.trackNumber),
          [1, 2],
        );
        expect(hub.playlist.map((t) => t.id).toSet().length, 5);
        expect(hub.rankingLabel, 'Artist picks');
      }
    },
  );
  test('Rankings use eligible counts, keep personal activity private and deduplicate', () {
    final plays = [
      for (final day in [0, 0, 7, 13, 27, 28, -1])
        (releaseId: 'neon-rain', playedAt: today.subtract(Duration(days: day))),
      (releaseId: 'glass-hours', playedAt: today),
    ];
    final local = ArtistHub(a, music, plays, today);
    expect(local.weeks, [1, 0, 2, 1]);
    expect(local.total, 4);
    expect(local.ranked.first.id, 'neon-rain');
    final shared = ArtistHub(
      a,
      music,
      plays,
      today,
      audience: (listeners: 4, plays: 12, tracks: {'slow-motion': 9}),
    );
    expect(shared.ranked.first.id, 'slow-motion');
    expect(shared.plays, {'neon-rain': 4});
    expect(shared.verified, isTrue);
  });
  test(
    'Bell follows, read and wishlist sync separately, unfollow silences alerts',
    () {
      ProviderContainer open(Memory store) {
        final c = ProviderContainer(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            musicProvider.overrideWithValue(music),
          ],
        );
        addTearDown(c.dispose);
        return c;
      }

      final store = Memory();
      final first = open(store);
      expect(first.read(artistPrefsProvider).contribute, isFalse);
      final ctrl = first.read(artistPrefsProvider.notifier);
      ctrl.bell(a);
      expect(
        first.read(listeningPreferencesProvider).artists,
        contains(a.name),
      );
      expect(first.read(unreadReleasesProvider), 2);
      ctrl.mark(['past-midnight']);
      ctrl.wish('nova-lane-tee', 'M');
      ctrl.contribute(true);
      final restored = open(store);
      expect(restored.read(unreadReleasesProvider), 1);
      expect(restored.read(artistPrefsProvider).wishlist, {
        'nova-lane-tee': 'M',
      });
      expect(restored.read(artistPrefsProvider).contribute, isTrue);
      final other = open(Memory());
      expect(other.read(artistPrefsProvider).wishlist, isEmpty);
      expect(other.read(unreadReleasesProvider), 0);
      restored.read(listeningPreferencesProvider.notifier).toggleArtist(a.name);
      expect(restored.read(artistPrefsProvider).alerts, isEmpty);
      expect(restored.read(unreadReleasesProvider), 0);
    },
  );
  ProviderContainer state(WidgetTester w) =>
      ProviderScope.containerOf(w.element(find.byType(NavigationBar)));
  const phone = Size(393, 852);
  testWidgets('Pick a shirt size, save it, and remove it from the wishlist', (
    w,
  ) async {
    await openScreen(w, '/home/artist/nova-lane/tee', size: phone);
    await tapText(w, 'M');
    await tapText(w, 'Save to wishlist');
    expect(state(w).read(artistPrefsProvider).wishlist, {'nova-lane-tee': 'M'});
    await w.tap(find.byTooltip('Wishlist'));
    await w.pumpAndSettle();
    expect(find.textContaining('Size M'), findsOneWidget);
    await w.tap(find.byTooltip('Remove Nova Lane Tour tee'));
    await w.pumpAndSettle();
    expect(find.text('No saved merch yet'), findsOneWidget);
  });
  testWidgets('Turn alerts on and mark release inbox read', (w) async {
    await openScreen(w, '/home/artist/nova-lane/alerts', size: phone);
    await tapText(w, 'In-app alerts');
    expect(state(w).read(unreadReleasesProvider), 1);
    await tapText(w, 'Open release inbox');
    await w.tap(find.byTooltip('Mark all read'));
    await w.pumpAndSettle();
    expect(state(w).read(unreadReleasesProvider), 0);
  });
  testWidgets('Copy only available songs into a personal playlist', (w) async {
    await openScreen(w, '/home/artist/nova-lane/picks', size: phone);
    await w.tap(find.byTooltip('Save as playlist'));
    await w.pumpAndSettle();
    final p = state(w).read(playlistsProvider).single;
    expect(p.name, 'Soft lights');
    expect(p.releaseIds, ['violet-skies', 'soft-tides', 'open-window']);
  });
}
