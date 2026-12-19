// Run explicitly with flutter test test/screen_review.dart.
// Add --dart-define=CAPTURE=build/review to export the actual Flutter surfaces.
import 'dart:io';

import 'package:sidewave/features/catalog/music_catalog.dart';

import 'party_fixture.dart';
import 'messages_fixture.dart';
import 'mixes_fixture.dart';

import 'package:sidewave/features/community/message_media.dart';

import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/main.dart';
import 'package:sidewave/features/search/search_activity.dart';
import 'package:sidewave/features/home/discovery.dart';
import 'package:sidewave/features/onboarding/listening_preferences.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/podcasts/saved_episodes.dart';
import 'package:sidewave/features/player/listening_history.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/account/api.dart';
import 'package:sidewave/features/catalog/catalog.dart';
import 'package:sidewave/features/player/preview_player.dart';
import 'package:sidewave/features/player/sleep_timer.dart';

const scalePercent = int.fromEnvironment('TEXT_PERCENT', defaultValue: 100);
const safeTop = int.fromEnvironment('SAFE_TOP');
const safeBottom = int.fromEnvironment('SAFE_BOTTOM');
const output = String.fromEnvironment('CAPTURE');
const width = int.fromEnvironment('WIDTH', defaultValue: 393);
const height = int.fromEnvironment('HEIGHT', defaultValue: 852);

class _Player extends PreviewPlayer {
  @override
  AudioPreview? build() => null;
  @override
  Duration get duration => const Duration(minutes: 3, seconds: 32);
  @override
  Duration get position => const Duration(seconds: 73);
  @override
  Stream<Duration> get positions => Stream.value(position);
  void show(PreviewStatus? s, {int index = 0}) =>
      state = s == null ? null : (release: catalog[index], status: s);
}

class _Data extends LocalStore {
  _Data() : super(null);
  final data = <String, Object>{};
  @override
  Object? read(String key) => data[key];
  @override
  void write(String key, Object value) {
    data[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final family = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await family.load();
    final root = Platform.environment['FLUTTER_ROOT']!;
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(
              '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytesSync(),
          ),
        ),
      );
    await icons.load();
    if (output.isNotEmpty) Directory(output).createSync(recursive: true);
  });
  for (int section = 1; section <= 22; section++) {
    testWidgets('Section $section at $width × $height', (t) async {
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scalePercent / 100;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final safe = FakeViewPadding(
        top: safeTop.toDouble(),
        bottom: safeBottom.toDouble(),
      );
      t.view.padding = safe;
      t.view.viewPadding = safe;
      addTearDown(t.view.resetPadding);
      addTearDown(t.view.resetViewPadding);
      t.view.physicalSize = Size(width.toDouble(), height.toDouble());
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final root = GlobalKey();
      final player = _Player();
      final local = _Data();
      final party = PartyFixture();
      final account = AccountController(
        section == 22
            ? MixFixture()
            : section == 18
            ? MessagesFixture()
            : section == 17
            ? party
            : AccountApi(
                secure: false,
                origin: Uri.parse('http://localhost:8080'),
              ),
        local,
      );
      if (section == 17 || section == 18 || section == 22) account.userId = 3;
      addTearDown(account.dispose);
      if (section != 1) {
        local.write('sidewave.profile.v1', {
          'displayName': 'Alex',
          'onboarded': true,
        });
        local.write('sidewave.listening.v1', {
          'artists': ['Nova Lane', 'Violet Relay', 'Maré Sol'],
          'podcasts': ['Deep Cut', 'The Quiet Hour'],
        });
        local.write('sidewave.saved.v1', [
          'glass-hours',
          'violet-skies',
          'blue-hour',
        ]);
        local.write('sidewave.searches.v1', ['Maré Sol', 'Deep Cut', 'Jazz']);
        local.write('sidewave.playlists.v1', [
          {
            'id': 'demo',
            'name': 'After hours',
            'releaseIds': ['violet-skies', 'glass-hours', 'night-service'],
          },
          {'id': 'empty', 'name': 'Sunday morning', 'releaseIds': <String>[]},
        ]);
        if (section == 21) {
          local.write('sidewave.artistPrefs.v1', {
            'alerts': ['nova-lane', 'violet-relay'],
            'wishlist': {'nova-lane-tee': 'M'},
            'read': ['violet-skies'],
            'contribute': false,
          });
          local.write('sidewave.plays.v1', [
            for (final day in [0, 1, 2, 6, 8, 14, 15, 23])
              {
                'releaseId': day.isEven ? 'neon-rain' : 'violet-skies',
                'playedAt': DateTime.now()
                    .subtract(Duration(days: day))
                    .toUtc()
                    .toIso8601String(),
              },
          ]);
        }
        if (section == 20) {
          local.write('sidewave.spoken.v1', {
            'speed': 1.25,
            'books': ['last-ferry'],
            'progress': [
              {'id': 'last-ferry-1', 'ms': 8140, 'done': false},
              {'id': 'the-sound-of-an-empty-room', 'ms': 6200, 'done': false},
            ],
            'marks': [
              {'id': 'last-ferry-1', 'ms': 5000},
              {'id': 'the-sound-of-an-empty-room', 'ms': 3000},
            ],
          });
          local.write('sidewave.savedEpisodes.v1', [
            'deep-cut/the-sound-of-an-empty-room',
          ]);
          local.write('sidewave.spoken.files.guest', [
            'the-sound-of-an-empty-room',
            'last-ferry-1',
            'field-notes-2',
          ]);
        }
        if (section == 19) {
          local.write('sidewave.discovery.v1', {
            'feedback': {'glass-hours': 'more'},
          });
        }
        if (section == 16 || section == 19) {
          local.write('sidewave.plays.v1', [
            for (final day in [0, 0, 0, 0, 1, 2, 2, 2, 3, 3, 4, 6, 6])
              {
                'releaseId': catalog[day % 3].id,
                'playedAt': DateTime.now()
                    .subtract(Duration(days: day))
                    .toUtc()
                    .toIso8601String(),
              },
          ]);
        }
        if (section == 15) {
          local.write('sidewave.organizer.v1', {
            'folders': [
              {'id': 'f', 'name': 'Road trips'},
              {'id': 'w', 'name': 'Weekends'},
            ],
            'sort': 'newest',
            'items': [
              {
                'id': 'demo',
                'folder': 'f',
                'pinned': true,
                'cover': 'soft-tides',
              },
              {'id': 'empty', 'rule': 'saved', 'folder': 'w'},
            ],
          });
        }
        local.write('sidewave.history.v1', [
          {
            'releaseId': 'glass-hours',
            'playedAt': DateTime.now().toIso8601String(),
          },
        ]);
        local.write('sidewave.savedEpisodes.v1', [
          'deep-cut/the-sound-of-an-empty-room',
        ]);
      }
      await t.pumpWidget(
        RepaintBoundary(
          key: root,
          child: ProviderScope(
            overrides: [
              if (section == 14)
                trendingTracksProvider.overrideWith(
                  (_) async => ['soft-tides', 'blue-hour', 'glass-hours'],
                ),
              if (section >= 21)
                musicProvider.overrideWithValue(MusicCatalog.expanded),
              localStoreProvider.overrideWithValue(local),
              accountProvider.overrideWithValue(account),
              previewPlayerProvider.overrideWith(() => player),
            ],
            child: const SidewaveApp(),
          ),
        ),
      );
      await t.pumpAndSettle();
      final ctx = t.element(find.byType(Navigator).first);
      final router = GoRouter.of(ctx);
      final container = ProviderScope.containerOf(ctx);
      container.read(previewPlayerProvider);
      if (output.isNotEmpty) {
        await t.runAsync(() async {
          for (int i = 0; i < 16; i++) {
            await precacheImage(AssetImage('assets/art/cover$i.jpg'), ctx);
          }
        });
      }
      final ids = <int>{};
      String route = '';
      Future<void> snap(int n) async {
        final id =
            '${section.toString().padLeft(2, "0")}.${n.toString().padLeft(2, "0")}';
        expect(ids.add(n), isTrue, reason: id);
        await t.pump();
        expect(t.takeException(), isNull, reason: id);
        expect(
          find.textContaining('no routes for location'),
          findsNothing,
          reason: id,
        );
        expect(find.byType(ErrorWidget), findsNothing, reason: id);
        final target =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        if (output.isNotEmpty) {
          await t.runAsync(() async {
            final shot = await target.toImage();
            final bytes = await shot.toByteData(format: ui.ImageByteFormat.png);
            File('$output/$id.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
            shot.dispose();
          });
        }
        debugPrint('Frame $id $route');
      }

      Future<void> go(String path, [int? n]) async {
        route = path;
        router.go(path);
        await t.pumpAndSettle();
        if (n != null) await snap(n);
      }

      Future<void> hit(Finder f, {bool settle = true}) async {
        if (f.evaluate().isEmpty) {
          final scroll = find
              .byType(Scrollable)
              .evaluate()
              .where(
                (e) =>
                    (e.widget as Scrollable).axisDirection ==
                    AxisDirection.down,
              )
              .lastOrNull;
          if (scroll != null) {
            await t.scrollUntilVisible(
              f,
              152,
              scrollable: find.byWidget(scroll.widget),
              maxScrolls: 12,
            );
          }
        }
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        if (settle) {
          await t.pumpAndSettle();
        } else {
          await t.pump();
        }
      }

      Future<void> tap(String label) => hit(find.text(label));
      Future<void> tip(String label) => hit(find.byTooltip(label));
      Future<void> enter(String text) async {
        await t.enterText(find.byType(TextField).first, text);
        await t.pumpAndSettle();
      }

      Future<void> pop() async {
        router.pop();
        await t.pumpAndSettle();
      }

      const release = '/home/release/violet-skies',
          artist = '/home/artist/nova-lane',
          show = '/home/podcast/deep-cut',
          episode = '$show/episode/the-sound-of-an-empty-room',
          playlist = '/library/playlist/demo',
          playerPath = '/now-playing',
          events = '/search/events';
      switch (section) {
        case 22:
          const path = '/home/listeners';
          await go('$path/discover', 1);
          await tap('Following');
          await snap(2);
          await tap('Liked');
          await snap(3);
          await tap('Discover');
          await enter('Night');
          await t.pump(const Duration(milliseconds: 320));
          await t.pumpAndSettle();
          await snap(4);
          await go('$path/mix?who=7', 5);
          await tip('Share mix');
          await snap(6);
          await pop();
          await go('/community/person?who=7', 7);
          await go('$path/edit', 8);
          await tap('Choose songs');
          await snap(9);
          await t.pageBack();
          await t.pumpAndSettle();
          await go('$path/invites', 10);
          await tap('Sent');
          await snap(11);
          await go('$path/friends?playlist=demo', 12);
          await tip('Invite Uma Rivera');
          await snap(13);
          await pop();
          await go('/friend-activity');
          await t.scrollUntilVisible(
            find.text('Last 24 hours'),
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          await snap(14);
        case 21:
          await go(artist, 1);
          await go('$artist/about', 2);
          await go('$artist/releases', 3);
          await tap('Singles');
          await snap(4);
          await go('/search/album/past-midnight', 5);
          await go('$artist/picks', 6);
          await go('$artist/merch', 7);
          await go('$artist/tee', 8);
          await go('$artist/vinyl', 9);
          await go('$artist/wishlist', 10);
          await go('$artist/alerts', 11);
          await go('/home/release-alerts', 12);
          await go('$artist/stats', 13);
        case 20:
          await go('/home/spoken', 1);
          await tap('Following');
          await snap(2);
          await tap('Saved');
          await snap(3);
          await tap('Downloads');
          await snap(4);
          await go('/home/spoken/book/last-ferry', 5);
          await go('/listen/last-ferry-1', 6);
          await tap('1.25×');
          await snap(8);
          await pop();
          await tip('Sleep timer');
          await snap(9);
          await pop();
          await tap('Chapters');
          await snap(7);
          await pop();
          await go('/listen/the-sound-of-an-empty-room', 10);
          await go('/home/spoken/bookmarks', 11);
        case 19:
          await go('/home/for-you', 1);
          await tap('Artists');
          await snap(2);
          await tap('Moods');
          await snap(3);
          await tap('Genres');
          await snap(4);
          await go('/home/for-you/weekly', 5);
          await go('/home/for-you/song?seed=violet-skies', 6);
          await go('/home/for-you/artist?seed=glass-hours', 7);
          await go('/home/for-you/tune', 8);
          await go('/home/for-you/song?seed=violet-skies');
          await tip('Recommendations for Violet Skies');
          await snap(9);
        case 18:
          await go('/home/messages', 1);
          await go('/community/chat?who=7', 2);
          await tip('Share music');
          await snap(3);
          await pop();
          await hit(find.byType(AttachmentCard).last);
          await snap(4);
          await pop();
          await go('/community/notifications', 5);
          await tap('Invites');
          await snap(6);
          await go('/notification-settings', 7);
          await go('/session?message=52', 8);
        case 17:
          await go('/session', 1);
          await tap('Join with code');
          await snap(2);
          await tap('Back to start');
          await tap('Start session');
          await snap(3);
          await tap('Queue');
          await snap(4);
          await tip('Options for Glass Hours');
          await snap(5);
          await pop();
          await t.drag(find.byType(ListView).first, const Offset(0, 1100));
          await t.pumpAndSettle();
          await tap('Listeners');
          await snap(6);
          await go('/friend-activity', 7);
          party.guest = true;
          await go('/session', 8);
        case 16:
          player.show(PreviewStatus.playing, index: 3);
          await go(playerPath, 1);
          await go('/now-playing/lyrics', 2);
          await go('/now-playing/sound');
          await tap('Crossfade');
          await tap('Bass boost');
          await snap(3);
          await go('/listening-stats', 4);
          await tap('Last 200 plays');
          await snap(5);
          await go('/now-playing/queue/sleep-timer');
          await tap('Custom timer');
          await snap(6);
          await tap('Cancel');
          await tap('End of track');
          await snap(7);
          await tap('Cancel timer');
        case 15:
          await go('/library/organize', 1);
          await tip('Sort playlists');
          await snap(2);
          await tap('Playlist name');
          await tap('Smart playlist');
          await snap(3);
          await pop();
          await go(playlist);
          await tip('Organize playlist');
          await snap(4);
          await tap('Move to folder');
          await snap(5);
          await tap('Road trips');
          await tip('Organize playlist');
          await tap('Change cover');
          await snap(6);
          await pop();
          await tip('Select tracks');
          await tap('Select all');
          await snap(7);
          await tap('Copy');
          await snap(8);
          await pop();
          await pop();
          await go('/library/playlist/empty', 9);
        case 14:
          await go('/search', 1);
          await go('/search/mood/focus', 2);
          await go('/search');
          await enter('gla');
          await snap(3);
          await tap('Albums (1)');
          await snap(4);
          await go('/search/album/glass-hours', 5);
          await go('/search');
          await enter('after hours');
          await snap(6);
          await go('/search/recent');
          await tap('Pause search history');
          await snap(7);
        case 13:
          final hidden = container.read(hiddenRecommendationsProvider.notifier);
          for (final r in catalog.skip(3).take(3)) {
            container.read(listeningHistoryProvider.notifier).record(r.id);
          }
          await go('/home', 1);
          await go('/home/daily', 2);
          hidden.hide('violet-skies');
          hidden.hide('glass-hours');
          await t.pumpAndSettle();
          await tip('Hidden recommendations');
          await snap(3);
          await pop();
          for (final r in catalog) {
            hidden.hide(r.id);
          }
          await go('/home', 4);
        case 1:
          await go('/welcome', 1);
          await tap('Get started');
          route = '/tour';
          await snap(2);
          await tap('Continue');
          route = '/profile/start';
          await enter('Alex');
          await snap(3);
          await enter('');
          await tap('Continue');
          expect(find.text('Enter a display name.'), findsOneWidget);
          await snap(4);
          await enter('Alex');
          await tap('Continue');
          route = '/setup';
          await snap(5);
          await enter('Maré');
          await snap(6);
          await tip('Clear search');
          await tap('Nova Lane');
          await tap('Orchard Vale');
          await tap('Violet Relay');
          await snap(7);
          await tap('Choose podcasts');
          await snap(8);
          await tap('Deep Cut');
          await snap(9);
          await hit(find.text('Finish setup'), settle: false);
          await t.pump(const Duration(milliseconds: 450));
          await snap(10);
          await t.pumpAndSettle();
          await snap(11);
          await tap('Edit listening preferences');
          await enter('Unknown artist');
          await snap(12);
        case 2:
          await go('/home', 1);
          await tap('Music');
          await snap(2);
          await tap('Podcasts');
          await snap(3);
          await tap('All');
          player.show(PreviewStatus.playing);
          await t.pumpAndSettle();
          await snap(4);
          player.show(null);
          await go('/home/following', 5);
          local.data.remove('sidewave.listening.v1');
          container.invalidate(listeningPreferencesProvider);
          await t.pumpAndSettle();
          await snap(6);
          await go(release, 7);
          await tip('Add to playlist');
          await snap(8);
          await pop();
          await tip('Share release');
          await snap(9);
          await pop();
          await go(artist, 10);
          await tip('Share artist');
          await snap(11);
          await pop();
          await go('$artist/similar', 12);
        case 3:
          await go('/search', 1);
          await go('/search/artists', 2);
          await go('/search/podcasts', 3);
          await go('/search');
          await enter('Violet');
          await snap(4);
          await enter('Lena Vale');
          await snap(5);
          await tap('Episodes (3)');
          await snap(6);
          await enter('Qwerty');
          await snap(7);
          await go('/search/recent', 8);
          await tap('Clear recent searches');
          await snap(9);
          await tap('Clear all');
          await snap(10);
          await go('/search/artists');
          await enter('Maré');
          await snap(11);
          await go('/search/podcasts');
          await tap('Music');
          await snap(12);
        case 4:
          await go(show, 1);
          await tap('About');
          await snap(2);
          await tap('Similar shows');
          await snap(3);
          await tap('Episodes');
          await enter('train');
          await snap(4);
          await enter('Qwerty');
          await snap(5);
          await tip('Clear episode search');
          await tip('Share show');
          await snap(6);
          await pop();
          await go(episode);
          await tap('Saved');
          await snap(7);
          await tap('Save episode');
          await snap(8);
          await tip('Share episode');
          await snap(9);
          await pop();
          await tip('More from this show');
          await snap(10);
          await pop();
          await go(show);
          await tip('Expand notes for The sound of an empty room');
          await snap(11);
          await go('$show/episode/missing', 12);

        case 5:
          await go('/library', 1);
          final saved = Map.of(local.data);
          local.data.clear();
          for (final provider in [
            savedReleasesProvider,
            playlistsProvider,
            listeningPreferencesProvider,
            savedEpisodesProvider,
            listeningHistoryProvider,
          ]) {
            container.invalidate(provider);
          }
          await t.pumpAndSettle();
          await snap(2);
          local.data.addAll(saved);
          for (final provider in [
            savedReleasesProvider,
            playlistsProvider,
            listeningPreferencesProvider,
            savedEpisodesProvider,
            listeningHistoryProvider,
          ]) {
            container.invalidate(provider);
          }
          await go('/library/saved', 3);
          await tap('Recently saved');
          await snap(4);
          await pop();
          await go('/library/artists', 5);
          await go('/library/podcasts', 6);
          await go('/library/podcasts/new-episodes', 7);
          await go('/library/podcasts/saved-episodes', 8);
          await go('/library/history', 9);
          local.data.clear();
          container.invalidate(listeningPreferencesProvider);
          container.invalidate(savedEpisodesProvider);
          container.invalidate(listeningHistoryProvider);
          await go('/library/artists', 10);
          await go('/library/podcasts/saved-episodes', 11);
          await go('/library/history', 12);
        case 6:
          await go('/library');
          await tap('New playlist');
          await snap(1);
          await tap('Cancel');
          await go('/library/playlist/empty', 2);
          await go(playlist, 3);
          await tap('Add samples');
          await snap(4);
          await tap('Saved');
          await snap(5);
          await tap('Blue Hour');
          await tap('Selected');
          expect(find.text('Add 1 sample'), findsOneWidget);
          await snap(6);
          await tip('Close sample picker');
          await tip('Playlist options');
          await snap(7);
          await tap('Edit playlist');
          await snap(8);
          await pop();
          await go('$playlist/find', 9);
          await go(playlist);
          await tip('Playlist options');
          await tap('Rename playlist');
          await snap(10);
          await tap('Cancel');
          await tip('Violet Skies options');
          await snap(11);
          await pop();
          await tip('Playlist options');
          await tap('Delete playlist');
          await snap(12);
        case 7:
          player.show(PreviewStatus.playing);
          await go(playerPath, 1);
          player.show(PreviewStatus.paused);
          await t.pumpAndSettle();
          await snap(2);
          player.show(PreviewStatus.unavailable);
          await t.pumpAndSettle();
          await snap(3);
          player.show(null);
          await t.pumpAndSettle();
          await snap(4);
          player.show(PreviewStatus.paused);
          await go('$playerPath/queue', 5);
          player.show(null);
          await t.pumpAndSettle();
          await snap(6);
          player.show(PreviewStatus.playing, index: 7);
          await t.pumpAndSettle();
          await snap(7);
          await go('$playerPath/queue/edit', 8);
          await go('$playerPath/speed', 9);
          container.read(previewSpeedProvider.notifier).select(1.5);
          await t.pumpAndSettle();
          await snap(10);
          await go('$playerPath/queue/sleep-timer', 11);
          container
              .read(sleepTimerProvider.notifier)
              .start(const Duration(minutes: 15));
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 350));
          await snap(12);
          container.read(sleepTimerProvider.notifier).cancel();
        case 8:
          for (final (i, release) in catalog.indexed) {
            final slug = release.genre.toLowerCase().replaceAll(
              RegExp('[^a-z0-9]+'),
              '-',
            );
            await go('/search/genre/$slug', i + 1);
            expect(find.text(release.genre), findsWidgets);
          }
          await go('/settings', 9);
          await tap('Reduce motion');
          await snap(10);
          await go('/profile', 11);
          await enter('');
          await tap('Save profile');
          await snap(12);
        case 9:
          await go(events, 1);
          await tap('San Francisco');
          await snap(2);
          await tap('Oakland');
          await tap('February');
          await snap(3);
          await tap('Following');
          await snap(4);
          local.data.remove('sidewave.listening.v1');
          container.invalidate(listeningPreferencesProvider);
          await t.pumpAndSettle();
          await snap(5);
          await go('$events/nova-echo', 6);
          await tap('Save event');
          await snap(7);
          await go('$events/saved', 8);
          await go('$events/nova-echo');
          await tap('Saved');
          await go('$events/saved', 9);
          await go('$events/nova-echo');
          await tip('Share event');
          await snap(10);
          await pop();
          await go('$events/tour/nova-lane', 11);
          await go('$events/venue/echo', 12);
        case 10:
          for (final (i, path) in [
            '/home/messages',
            '/chat',
            '/library/person',
            '/library/listeners',
            '/library/listeners?tab=following',
            '/invite',
            '/comments',
          ].indexed) {
            await go(path, i + 1);
            if (i == 3 || i == 4) {
              expect(
                t
                    .widget<ChoiceChip>(
                      find.widgetWithText(ChoiceChip, 'Following'),
                    )
                    .selected,
                i == 4,
              );
            }
          }
          await tap('18');
          await snap(8);
          await tip('Options for Rae Morgan');
          await snap(9);
          await pop();
          await go('/rating', 10);
          account.userId = 3;
          account.receipt = '3aa9e72c-fake';
          await go('/feedback', 11);
          await go('/feedback-received', 12);
        case 11:
          for (final (i, path) in [
            'splash',
            'signup',
            'plans',
            'plus',
            'membership',
            'confirmed',
            'notifications',
            'downloads',
            'offline',
            'activity',
            'goal',
            'widgets',
          ].indexed) {
            await go('/$path', i + 1);
          }
        case 12:
          for (final (i, path) in [
            'story',
            'video',
            'scan',
            'record',
            'video-recorder',
            'trim',
            'style',
            'upload',
            'ask',
            'calendar',
            'devices',
            'session',
          ].indexed) {
            await go('/$path', i + 1);
          }
      }
      expect(
        ids.length,
        section == 22
            ? 14
            : section == 21
            ? 13
            : section == 20
            ? 11
            : section == 19
            ? 9
            : section >= 17
            ? 8
            : section == 16
            ? 7
            : section == 15
            ? 9
            : section == 14
            ? 7
            : section == 13
            ? 4
            : 12,
      );
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
    });
  }
}
