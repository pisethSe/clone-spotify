import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/account/api.dart';
import 'package:sidewave/main.dart';

class TestServer {
  int version = 0;
  Json? saved;
  int? error;
  int requests = 0;
  bool online = true;
  final listener = {
    'id': 3,
    'displayName': 'Rain',
    'email': 'rain@example.test',
  };
  Completer<void>? block;
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    http.Response response(Json value, [int status = 200]) =>
        http.Response(jsonEncode(value), status);
    if (path.startsWith('/_api/auth/')) {
      if (path.endsWith('/logout')) online = false;
      if (path.endsWith('/session') && !online) return response({}, 401);
      return response({
        'json': {'user': listener},
      });
    }
    expect(request.headers['X-Sidewave-Account'], '3');
    if (path.endsWith('/feedback')) {
      return response({'id': 'ee688234-82b1-4a8d-87de-d3cc9e904a59'}, 201);
    }
    if (request.method == 'GET') {
      return response({'revision': version, 'data': saved});
    }
    final body = jsonDecode(request.body);
    requests++;
    await block?.future;
    if (error != null) return response({}, error!);
    if (body['revision'] != version) return response({}, 409);
    saved = body['data'];
    return response({'revision': ++version});
  }

  AccountController app() => AccountController(
    AccountApi(
      client: MockClient(handle),
      origin: Uri.parse('http://localhost:8080'),
      secure: false,
    ),
    LocalStore(null),
  );
}

void main() {
  test('A guest never contributes data to the new library or reads the account after sign out', () async {
    final server = TestServer();
    final app = server.app();
    addTearDown(app.dispose);
    await app.restore();
    expect(app.signedIn, isTrue);
    app.store.write('sidewave.saved.v1', ['violet-skies']);
    app.store.write('sidewave.savedEpisodes.v1', ['deep-cut/one']);
    app.store.write('sidewave.events.v1', ['nova-echo']);
    app.store.write('sidewave.goal.v1', 5);
    app.store.write('sidewave.ratings.v1', {'deep-cut': 4});
    app.store.write('sidewave.recentSearches.v1', ['private search']);
    await app.sync();
    expect(server.saved!['goal'], 5);
    expect(server.saved!['ratings'], {'deep-cut': 4});
    expect(server.saved!['savedEvents'], ['nova-echo']);
    expect(server.saved!['savedEpisodes'], ['deep-cut/one']);
    expect(jsonEncode(server.saved), isNot(contains('private search')));
    await app.signOut();
    expect(app.signedIn, isFalse);
    expect(app.store.read('sidewave.saved.v1'), isNull);
    expect(server.requests, 1);
  });
  test('Conflicts protect both copies until explicit reload', () async {
    final server = TestServer();
    final a = server.app(), b = server.app();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await a.restore();
    await b.restore();
    a.store.write('sidewave.goal.v1', 7);
    await a.sync();
    b.store.write('sidewave.goal.v1', 10);
    await b.sync();
    expect(b.status, SyncState.conflict);
    expect(b.store.read('sidewave.goal.v1'), 10);
    await b.sync();
    expect(server.requests, 2);
    await b.signOut();
    expect(b.signedIn, isTrue);
    await b.reload();
    expect(b.store.read('sidewave.goal.v1'), 7);
    expect(b.dirty, isFalse);
  });
  test(
    'Retry and queue writes made while the previous revision is saving',
    () async {
      final server = TestServer()..error = 500;
      final app = server.app();
      addTearDown(app.dispose);
      await app.restore();
      app.store.write('sidewave.goal.v1', 5);
      await app.sync();
      expect(app.status, SyncState.failed);
      server.error = null;
      server.block = Completer<void>();
      final write = app.sync();
      app.store.write('sidewave.goal.v1', 10);
      server.block!.complete();
      await write;
      expect(server.requests, 3);
      expect(app.revision, 2);
      expect(server.saved!['goal'], 10);
      expect(app.dirty, isFalse);
    },
  );
  testWidgets(
    'Email registration validates the form and loads a separate account',
    (tester) async {
      final server = TestServer(), account = server.app();
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(account.dispose);
      account.nextRoute = '/register';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [accountProvider.overrideWithValue(account)],
          child: const SidewaveApp(),
        ),
      );
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Enter a display name.'), findsOneWidget);
      for (final (i, word) in [
        'Rain',
        'rain@example.test',
        'example-password',
      ].indexed) {
        await tester.enterText(find.byType(TextField).at(i), word);
      }
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(account.signedIn, isTrue);
      expect(account.nextRoute, '/setup');
    },
  );
  testWidgets('Feedback confirmation uses a returned receipt', (tester) async {
    final account = TestServer().app();
    addTearDown(account.dispose);
    await account.restore();
    account.nextRoute = '/feedback';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [accountProvider.overrideWithValue(account)],
        child: const SidewaveApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'Add a wider concert filter.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Send feedback'));
    await tester.pumpAndSettle();
    expect(find.textContaining('EE688234'), findsOneWidget);
  });
}
