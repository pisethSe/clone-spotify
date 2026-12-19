import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/core/theme/sidewave_theme.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/account/api.dart';
import 'package:sidewave/features/shared/shared_page.dart';
import 'package:sidewave/features/shared/shared_playlists.dart';

class SharedFixture {
  int reads = 0;
  bool conflict = false;
  bool revoked = false;
  final posts = <Json>[];
  final item = <String, dynamic>{
    'id': 'mix-id',
    'name': 'After hours',
    'role': 'owner',
    'revision': 5,
    'releaseIds': ['blue-hour', 'violet-skies'],
    'members': [
      {'id': 7, 'name': 'Mara', 'role': 'owner'},
      {'id': 9, 'name': 'Jo', 'role': 'editor'},
    ],
    'invites': [],
  };
  late final app = AccountController(
    AccountApi(
      client: MockClient(handle),
      secure: false,
      origin: Uri.parse('http://localhost:8873'),
    ),
    LocalStore(null),
  )..userId = 7;
  Future<http.Response> handle(http.Request request) async {
    http.Response response(Json body, [int status = 200]) =>
        http.Response(jsonEncode(body), status);
    expect(request.headers['X-Sidewave-Account'], '7');
    expect(request.url.path, '/_api/account/shared');
    if (revoked) return response({'error': 'Access removed.'}, 404);
    if (request.method == 'GET') {
      reads++;
      return response({
        'playlists': [item],
      });
    }
    final body = jsonDecode(request.body) as Json;
    posts.add(body);
    if (conflict) {
      item['name'] = 'Latest version';
      item['revision'] = 6;
      return response({'error': 'Review the latest version.'}, 409);
    }
    item['revision'] = (item['revision'] as int) + 1;
    if (body['action'] == 'edit') item['releaseIds'] = body['releaseIds'];
    return response({
      'id': item['id'],
      'revision': item['revision'],
      if (body['action'] == 'invite') 'code': 'test-invite',
    });
  }
}

Future<void> mount(
  WidgetTester t,
  SharedFixture? fixture, {
  String? id = 'mix-id',
}) async {
  t.view.physicalSize = const Size(355, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  if (fixture != null) addTearDown(fixture.app.dispose);
  await t.pumpWidget(
    ProviderScope(
      overrides: [accountProvider.overrideWithValue(fixture?.app)],
      child: MaterialApp(
        theme: sidewaveTheme(),
        home: SharedPage(id: id),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('Versioned commands keep the original order and revision', () {
    final copy = SharedMix.fromJson(SharedFixture().item);
    expect(copy.edit(title: 'Dawn'), {
      'id': 'mix-id',
      'name': 'Dawn',
      'action': 'edit',
      'revision': 5,
      'releaseIds': ['blue-hour', 'violet-skies'],
    });
    expect(() => copy.tracks.add('a'), throwsUnsupportedError);
  });
  testWidgets('Guest sees sign in without playlist data', (t) async {
    await mount(t, null, id: null);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Create'), findsNothing);
  });
  testWidgets('Viewer can listen without editing or inviting', (t) async {
    final fixture = SharedFixture()..item['role'] = 'viewer';
    await mount(t, fixture);
    expect(find.text('Violet Skies'), findsOneWidget);
    expect(find.text('Add track'), findsNothing);
    expect(find.text('Rename'), findsNothing);
    expect(find.text('Invite'), findsNothing);
    expect(find.text('Leave playlist'), findsOneWidget);
  });
  testWidgets('Editor reorders the tracks using the version on screen', (
    t,
  ) async {
    final fixture = SharedFixture()..item['role'] = 'editor';
    await mount(t, fixture);
    expect(find.text('Invite'), findsNothing);
    await t.tap(find.byTooltip('Options for Blue Hour'));
    await t.pumpAndSettle();
    await t.tap(find.text('Move down'));
    await t.pumpAndSettle();
    expect(fixture.posts.single['releaseIds'], ['violet-skies', 'blue-hour']);
    expect(fixture.posts.single['revision'], 5);
    expect(
      t.getTopLeft(find.text('Blue Hour')).dy,
      greaterThan(t.getTopLeft(find.text('Violet Skies')).dy),
    );
  });
  testWidgets('Only the owner can create an invite and the code closes', (
    t,
  ) async {
    final fixture = SharedFixture();
    await mount(t, fixture);
    await t.tap(find.text('Invite'));
    await t.pumpAndSettle();
    await t.tap(find.text('Viewer'));
    await t.pumpAndSettle();
    expect(fixture.posts.single['role'], 'viewer');
    expect(find.text('test-invite'), findsOneWidget);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('test-invite'), findsNothing);
  });
  testWidgets('Lost edit refreshes and does not replay the stale command', (
    t,
  ) async {
    final fixture = SharedFixture()..conflict = true;
    await mount(t, fixture);
    await t.tap(find.text('Add track'));
    await t.pumpAndSettle();
    await t.tap(find.text('The Long Way'));
    await t.pumpAndSettle();
    expect(fixture.posts.length, 1);
    expect(find.text('Latest version'), findsOneWidget);
    expect(find.text('Review the latest version.'), findsWidgets);
  });
  testWidgets('Refresh removes inaccessible content', (t) async {
    final fixture = SharedFixture();
    await mount(t, fixture);
    fixture.revoked = true;
    await t.tap(find.byTooltip('Refresh playlists'));
    await t.pumpAndSettle();
    expect(find.text('Access removed.'), findsOneWidget);
    expect(find.text('After hours'), findsNothing);
    expect(find.text('Blue Hour'), findsNothing);
  });
}
