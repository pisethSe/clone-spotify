import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/core/theme/sidewave_theme.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/account/api.dart';
import 'package:sidewave/features/together/downloads.dart';
import 'package:sidewave/features/together/download_page.dart';
import 'package:sidewave/features/together/room.dart';
import 'package:sidewave/features/together/room_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AccountController account;
  late LocalStore store;
  late List<Json> actions;
  var failing = false, denied = false, ended = false, host = 3, playing = false;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = LocalStore(await SharedPreferences.getInstance());
    actions = [];
    failing = false;
    denied = false;
    ended = false;
    host = 3;
    playing = false;
    final api = AccountApi(
      origin: Uri.parse("http://localhost:8882"),
      secure: false,
      client: MockClient((request) async {
        if (failing) throw http.ClientException("Disconnected");
        if (denied) return http.Response("{}", 401);
        if (request.url.path.contains("/auth/")) {
          return http.Response('{"json":{}}', 200);
        }
        expect(request.headers["X-Sidewave-Account"], "3");
        final data = jsonDecode(request.body) as Json;
        actions.add(data);
        if (request.url.path.endsWith("devices")) {
          return http.Response(
            jsonEncode({
              'devices': [
                {
                  'id': data['id'],
                  'label': 'This iPhone',
                  'alerts': data['enabled'] ?? false,
                },
              ],
              'grants': [],
            }),
            200,
          );
        }
        expect(request.url.path, '/_api/account/rooms');
        final room = {
          'id': 'abc',
          'revision': 4,
          'host': host,
          'code': host == 3 ? '0123456789' : null,
          'index': 0,
          'position': 500,
          'playing': playing,
          'queue': [
            {'title': 'Violet Skies', 'durationMs': 5800, 'id': 'violet-skies'},
          ],
          'people': [
            {'id': 3, 'name': 'Ari', 'online': true},
            {'id': 4, 'name': 'Uma', 'online': true},
          ],
        };
        return http.Response(jsonEncode({'room': ended ? null : room}), 200);
      }),
    );
    account = AccountController(api, store)..userId = 3;
  });
  tearDown(() {
    account.dispose();
  });
  test(
    'offline grants expire and remain scoped to a listener and installation',
    () async {
      final a = Downloads(account);
      final first = a.file('violet-skies');
      a.cache['violet-skies'] = {
        'size': 200,
        'expires': DateTime.now()
            .add(const Duration(days: 1))
            .toIso8601String(),
      };
      a.persist();
      await store.flush();
      a.dispose();
      final restored = Downloads(account);
      expect(restored.file('violet-skies'), first);
      expect(restored.valid('violet-skies'), isTrue);
      restored.cache['violet-skies']!['expires'] = '2020-01-01T00:00:00Z';
      expect(await restored.source('violet-skies'), isNull);
      restored.dispose();
      account.userId = 4;
      final b = Downloads(account);
      expect(b.cache, isEmpty);
      expect(b.file('violet-skies'), isNot(first));
      b.dispose();
    },
  );
  test('cold start without connectivity offers saved music only, sign-out removes that shortcut', () async {
    store.write(account.offlineKey, 3);
    final d = Downloads(account);
    d.cache['violet-skies'] = {'size': 200, 'expires': '2030-06-01T00:00:00Z'};
    d.persist();
    await store.flush();
    d.dispose();
    failing = true;
    final cold = AccountController(account.api, store);
    await cold.restore();
    expect(cold.nextRoute, '/offline');
    expect(cold.offlineOwner, 3);
    expect(cold.signedIn, isFalse);
    final saved = Downloads(cold);
    await saved.refresh();
    expect(saved.cache.length, 1);
    expect(actions, isEmpty);
    saved.dispose();
    cold.dispose();
    failing = false;
    await account.signOut();
    failing = true;
    final next = AccountController(account.api, store);
    await next.restore();
    expect(next.offlineOwner, isNull);
    next.dispose();
  });
  test('a denied session never falls back to a cached profile', () async {
    store.write(account.offlineKey, 3);
    await store.flush();
    denied = true;
    final launch = AccountController(account.api, store);
    await launch.restore();
    await store.flush();
    expect(launch.offlineOwner, isNull);
    expect(store.read(account.offlineKey), 0);
    launch.dispose();
  });
  test(
    'consent is requested only on opt-in and refusal sends no change',
    () async {
      bool allow = false;
      int prompts = 0;
      final d = Downloads(
        account,
        permission: () async {
          prompts++;
          return allow;
        },
      );
      await d.refresh();
      expect(prompts, 0);
      await d.change('alerts', {'enabled': true});
      expect(d.alerts, isFalse);
      expect(d.message, contains("Notifications are off"));
      expect(actions.length, 1);
      allow = true;
      await d.change('alerts', {'enabled': true});
      expect(d.alerts, isTrue);
      await d.change('alerts', {'enabled': false});
      expect(prompts, 2);
      expect(d.alerts, isFalse);
      d.dispose();
    },
  );
  test('room commands include revision and room, reconnect never replays a command', () async {
    final room = Room(account);
    await room.sync();
    expect(room.host, isTrue);
    expect(await room.act('add', {'track': 'blue-hour'}), isTrue);
    expect(actions.last, {
      'action': 'add',
      'revision': 4,
      'room': 'abc',
      'track': 'blue-hour',
    });
    failing = true;
    expect(await room.act('play'), isFalse);
    expect(room.reconnecting, isTrue);
    failing = false;
    host = 4;
    await room.sync();
    expect(room.reconnecting, isFalse);
    expect(room.host, isFalse);
    expect(actions.last['action'], 'sync');
    ended = true;
    await room.sync();
    expect(room.snapshot, isNull);
    expect(room.message, contains('ended'));
    room.dispose();
  });
  test('a paused timeline stays still and a running one advances from the last snapshot', () async {
    final r = Room(account);
    await r.sync();
    expect(r.position, 500);
    playing = true;
    await r.sync();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(r.position, greaterThan(500));
    r.dispose();
  });
  testWidgets('download, device and room controls fit a compact phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> show(Widget page) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [accountProvider.overrideWithValue(account)],
          child: MaterialApp(theme: sidewaveTheme(), home: page),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await show(const DownloadPage('downloads'));
    expect(find.text('Offline listening'), findsOneWidget);
    await show(const DownloadPage('devices', key: ValueKey(1)));
    expect(find.text('Download alerts'), findsOneWidget);
    await show(const RoomPage());
    expect(find.text('Hosting session'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
