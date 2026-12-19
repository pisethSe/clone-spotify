import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/library/organizer.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/player/listening_history.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText;

final fixtures = [
  {
    'id': 'a',
    'name': 'Weekend',
    'releaseIds': ['blue-hour', 'missing', 'glass-hours'],
  },
  {
    'id': 'b',
    'name': 'Afternoon',
    'releaseIds': ['glass-hours'],
  },
  {'id': 'c', 'name': 'Empty', 'releaseIds': <String>[]},
];

ProviderContainer scope(AccountStore store) {
  final app = ProviderContainer(
    overrides: [localStoreProvider.overrideWithValue(store)],
  );
  addTearDown(app.dispose);
  return app;
}

void main() {
  late AccountStore store;
  late ProviderContainer app;
  setUp(() {
    store = AccountStore(
      {
        'playlists': fixtures,
        'profile': {
          'artists': ['Nova Lane'],
        },
      },
      'Sam',
      () {},
    );
    app = scope(store);
  });
  test('restores organization from a second account store and keeps lists when a folder is removed', () {
    final edit = app.read(organizerProvider.notifier);
    final f = edit.saveFolder('Trips')!;
    edit.move('c', f);
    edit.pin('c');
    edit.cover('c', 'open-window');
    edit.sort(PlaylistSort.name);
    edit.saveFolder('Vacation', id: f);
    final other = scope(
      AccountStore(jsonDecode(jsonEncode(store.document())), 'Sam', () {}),
    );
    expect(other.read(libraryPlaylistsProvider).map((p) => p.id), [
      'c',
      'b',
      'a',
    ]);
    final meta = other.read(organizerProvider);
    expect(meta['c'].cover, 'open-window');
    expect(meta.folders[meta['c'].folder], 'Vacation');
    other.read(organizerProvider.notifier).removeFolder(f);
    expect(other.read(organizerProvider)['c'].folder, isNull);
    expect(other.read(organizerProvider)['c'].pinned, isTrue);
    expect(other.read(playlistsProvider), hasLength(3));
    other.read(playlistsProvider.notifier).delete('c');
    expect(other.read(organizerProvider).items, isEmpty);
  });
  test('live rules update without writing derived tracks or accepting manual edits', () {
    final edit = app.read(organizerProvider.notifier);
    final lists = app.read(playlistsProvider.notifier);
    List<String> matches() =>
        app.read(libraryPlaylistsProvider).last.releaseIds;
    edit.rule('c', SmartRule.saved);
    expect(matches(), isEmpty);
    app.read(savedReleasesProvider.notifier).toggle('blue-hour');
    expect(matches(), ['blue-hour']);
    expect(lists.bulk('c', {'blue-hour'}, remove: true), isFalse);
    expect(lists.bulk('a', {'blue-hour'}, target: 'c', remove: true), isFalse);
    expect(lists.bulk('c', {'blue-hour'}, target: 'b'), isTrue);
    edit.rule('c', SmartRule.followed);
    expect(matches(), ['violet-skies']);
    edit.rule('c', SmartRule.recent);
    app.read(listeningHistoryProvider.notifier).record('soft-tides');
    expect(matches(), ['soft-tides']);
    lists.addReleases('c', ['blue-hour']);
    expect(app.read(playlistsProvider).last.releaseIds, isEmpty);
    expect((store.document()['playlists'] as List).last['releaseIds'], isEmpty);
  });
  test('batch edits deduplicate, preserve source order and retain unavailable tracks', () {
    final controller = app.read(playlistsProvider.notifier);
    expect(
      controller.bulk('a', {'missing'}, target: 'c', remove: true),
      isFalse,
    );
    expect(
      controller.bulk('a', {'glass-hours', 'blue-hour'}, target: 'c'),
      isTrue,
    );
    expect(app.read(playlistsProvider).last.releaseIds, [
      'blue-hour',
      'glass-hours',
    ]);
    expect(
      controller.bulk(
        'a',
        {'glass-hours', 'blue-hour'},
        target: 'b',
        remove: true,
      ),
      isTrue,
    );
    expect(app.read(playlistsProvider).first.releaseIds, ['missing']);
    expect(app.read(playlistsProvider)[1].releaseIds, [
      'glass-hours',
      'blue-hour',
    ]);
    expect(controller.bulk('b', {'blue-hour'}, remove: true), isTrue);
    expect(app.read(playlistsProvider)[1].releaseIds, ['glass-hours']);
  });
  test('a full destination rejects the entire move', () {
    final full = scope(
      AccountStore(
        {
          'playlists': [
            ...fixtures,
            {
              'id': 'x',
              'name': 'Full',
              'releaseIds': List.generate(100, (i) => 'id-$i'),
            },
          ],
        },
        'Sam',
        () {},
      ),
    );
    final original = full.read(playlistsProvider);
    expect(
      full
          .read(playlistsProvider.notifier)
          .bulk('a', {'blue-hour'}, target: 'x', remove: true),
      isFalse,
    );
    expect(full.read(playlistsProvider), same(original));
  });
  testWidgets('organize, pin, filter by artist, then move a selection', (
    t,
  ) async {
    await openScreen(
      t,
      '/library',
      size: const Size(393, 852),
      seed: {'sidewave.playlists.v1': jsonEncode(fixtures)},
    );
    Future<void> tip(String label) async {
      await t.tap(find.byTooltip(label));
      await t.pumpAndSettle();
    }

    await tip('Organize playlists');
    await tip('Organize Weekend');
    await tapText(t, 'Pin playlist');
    await tapText(t, 'Pinned');
    expect(find.text('Afternoon'), findsNothing);
    await t.enterText(find.byType(TextField), 'Olive');
    await t.pumpAndSettle();
    await tapText(t, 'Weekend');
    await tip('Select tracks');
    await tapText(t, 'Blue Hour');
    await tapText(t, 'Move');
    await tapText(t, 'Afternoon');
    expect(find.text('Blue Hour'), findsNothing);
    expect(find.text('Glass Hours'), findsOneWidget);
  });
  testWidgets('choose and reset cover art on an empty playlist', (t) async {
    await openScreen(
      t,
      '/library/playlist/c',
      size: const Size(393, 852),
      seed: {'sidewave.playlists.v1': jsonEncode(fixtures)},
    );
    final provider = ProviderScope.containerOf(
      t.element(find.byType(NavigationBar)),
    );
    Future<void> openCover() async {
      await t.tap(find.byTooltip('Organize playlist'));
      await t.pumpAndSettle();
      await tapText(t, 'Change cover');
    }

    await openCover();
    await t.tap(find.byTooltip('Use Soft Tides cover'));
    await t.pumpAndSettle();
    expect(provider.read(organizerProvider)['c'].cover, 'soft-tides');
    await openCover();
    await tapText(t, 'Automatic');
    expect(provider.read(organizerProvider)['c'].cover, isNull);
  });
  testWidgets('a smart playlist can be created and its rule changed', (
    t,
  ) async {
    await openScreen(
      t,
      '/library/organize',
      size: const Size(393, 852),
      seed: {'sidewave.saved.v1': '["blue-hour"]'},
    );
    await tapText(t, 'Smart playlist');
    await t.enterText(find.byType(TextField), 'Warm up');
    await t.pumpAndSettle();
    await tapText(t, 'Create playlist');
    expect(find.text('Warm up'), findsOneWidget);
    expect(find.text('Blue Hour'), findsOneWidget);
    expect(find.text('Add samples'), findsNothing);
    await tapText(t, 'Edit rule');
    await tapText(t, 'Recently played');
    await tapText(t, 'Save rule');
    expect(find.text('Blue Hour'), findsNothing);
    expect(find.textContaining('No matches yet'), findsOneWidget);
  });
}
