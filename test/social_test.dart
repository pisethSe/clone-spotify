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
import 'package:sidewave/features/community/social_page.dart';

class Fixture {
  final me = <String, dynamic>{
    'name': 'Mara',
    'id': 5,
    'handle': 'mararadio',
    'listed': false,
    'private': true,
    'alerts': true,
    'messages': 'mutual',
    'revision': 1,
    'bio': '',
  };
  final person = <String, dynamic>{
    'name': 'Jon',
    'id': 8,
    'handle': 'jon_8',
    'relation': 'none',
    'private': true,
    'canMessage': false,
  };
  final rows = <Json>[];
  final posts = <Json>[];
  final queries = <Map<String, String>>[];
  bool active = true, fail = false;
  late final account = AccountController(
    AccountApi(
      origin: Uri.parse('http://localhost:8875'),
      secure: false,
      client: MockClient(handle),
    ),
    LocalStore(null),
  )..userId = 5;
  Future<http.Response> handle(http.Request req) async {
    expect(req.headers['X-Sidewave-Account'], '5');
    http.Response respond(Json data, [int status = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(data)), status);
    if (req.method == 'GET') {
      queries.add(req.url.queryParameters);
      final before = int.tryParse(req.url.queryParameters['before'] ?? '');
      final page = before == null
          ? rows
          : rows.where((r) => r['id'] < before).toList();
      return respond({
        'me': active ? me : null,
        'person': person,
        'requests': 0,
        'unread': 1,
        'rows': page.take(50).toList(),
        'more': page.length > 50,
      });
    }
    final post = jsonDecode(req.body) as Json;
    posts.add(post);
    if (fail) return respond({'error': 'Try again.'}, 503);
    if (post['action'] == 'follow') person['relation'] = 'pending';
    if (post['action'] == 'profile') active = true;
    return respond({'ok': true});
  }

  Future<void> show(
    WidgetTester t,
    String view, [
    Map<String, String> params = const {},
  ]) async {
    addTearDown(account.dispose);
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        overrides: [accountProvider.overrideWithValue(account)],
        child: MaterialApp(
          theme: sidewaveTheme(),
          home: SocialPage(view, params),
        ),
      ),
    );
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets('A new listener must opt in with a valid handle', (t) async {
    final f = Fixture()..active = false;
    await f.show(t, 'inbox');
    expect(find.text('Create community profile'), findsOneWidget);
    await t.tap(find.text('Create community profile'));
    await t.pumpAndSettle();
    expect(f.posts, isEmpty);
    await t.enterText(find.byType(TextField).first, 'Mara');
    await t.enterText(find.byType(TextField).at(1), 'MaRaRadio');
    await t.tap(find.text('Create community profile'));
    await t.pumpAndSettle();
    expect(f.posts.single['listed'], false);
    expect(f.posts.single['private'], true);
    expect(f.posts.single['messages'], 'mutual');
    expect(f.posts.single['handle'], 'mararadio');
    expect(find.text('Find listeners'), findsOneWidget);
  });
  testWidgets('Request access to a private profile without a DM action', (
    t,
  ) async {
    final f = Fixture();
    await f.show(t, 'person', {'who': '8'});
    expect(find.text('Message'), findsNothing);
    await t.tap(find.text('Request to follow'));
    await t.pumpAndSettle();
    expect(f.posts.single, {'action': 'follow', 'who': 8});
    expect(find.text('Cancel request'), findsOneWidget);
  });
  testWidgets('Search for an exact handle and switch to requests', (t) async {
    final f = Fixture();
    await f.show(t, 'people');
    await t.enterText(find.byType(TextField), '@jon_8');
    await t.pump(const Duration(milliseconds: 380));
    await t.pumpAndSettle();
    expect(f.queries.last['q'], '@jon_8');
    await t.ensureVisible(find.text('Requests'));
    await t.pumpAndSettle();
    await t.tap(find.text('Requests'));
    await t.pumpAndSettle();
    expect(f.queries.last['mode'], 'requests');
    expect(find.text('No pending requests.'), findsOneWidget);
  });
  testWidgets('Chat marks only the open thread read and keeps a failed draft', (
    t,
  ) async {
    final f = Fixture()..person['canMessage'] = true;
    f.rows.add({
      'id': 27,
      'recipient': 5,
      'sender': 8,
      'body': 'Ready?',
      'seen': false,
    });
    await f.show(t, 'chat', {'who': '8'});
    expect(f.posts.single, {'action': 'read', 'who': 8, 'through': 27});
    f.fail = true;
    await t.enterText(find.byType(TextField), 'Yes');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();
    final send = f.posts.last;
    expect(send['action'], 'message');
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'Yes');
    f.fail = false;
    f.rows.single['seen'] = true;
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();
    expect(f.posts.last['nonce'], send['nonce']);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
  });
  testWidgets(
    'A long conversation keeps older pages while polling for new messages',
    (t) async {
      final f = Fixture()..person['canMessage'] = true;
      Json message(int id) => {
        'id': id,
        'sender': 8,
        'recipient': 5,
        'body': 'Track $id',
        'seen': true,
      };
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      f.rows.addAll(List.generate(51, (i) => message(51 - i)));
      await f.show(t, 'chat', {'who': '8'});
      final list = find.byType(Scrollable).first;
      t.state<ScrollableState>(list).position.jumpTo(0);
      await t.pumpAndSettle();
      await t.tap(find.text('Earlier messages'));
      await t.pumpAndSettle();
      expect(f.queries.last['before'], '2');
      t.state<ScrollableState>(list).position.jumpTo(0);
      await t.pumpAndSettle();
      expect(find.text('Track 1'), findsOneWidget);
      f.rows.insert(0, message(52)..['seen'] = false);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(f.posts.last['through'], 52);
      expect(find.text('Track 1'), findsOneWidget);
      expect(find.text('Earlier messages'), findsNothing);
      t
          .state<ScrollableState>(list)
          .position
          .jumpTo(t.state<ScrollableState>(list).position.maxScrollExtent);
      await t.pumpAndSettle();
      expect(find.text('Track 52'), findsOneWidget);
    },
  );
  testWidgets('Episode reply carries the thread root and correct episode', (
    t,
  ) async {
    const episode = 'deep-cut/the-sound-of-an-empty-room';
    final f = Fixture();
    f.rows.add({
      'author': 8,
      'name': 'Jon',
      'handle': 'jon_8',
      'id': 3,
      'body': 'Test',
      'likes': 1,
      'liked': false,
    });
    await f.show(t, 'comments', {'episode': episode});
    final original = t.state<EditableTextState>(find.byType(EditableText));
    await t.tap(find.text('Reply'));
    await t.pumpAndSettle();
    expect(
      t.state<EditableTextState>(find.byType(EditableText)),
      same(original),
    );
    expect(
      t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
    await t.enterText(find.byType(TextField), 'I agree');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();
    expect(f.posts.single['parent'], 3);
    expect(f.posts.single['episode'], episode);
  });
  testWidgets('Profile management hides moderation from ordinary accounts', (
    t,
  ) async {
    final f = Fixture();
    await f.show(t, 'inbox');
    expect(find.text('Review reports'), findsNothing);
    expect(find.byTooltip('Notifications'), findsOneWidget);
  });
  testWidgets(
    'Report a discussion contribution without submitting text as evidence',
    (t) async {
      final f = Fixture();
      f.rows.add({
        'author': 8,
        'name': 'Jon',
        'handle': 'jon_8',
        'id': 3,
        'body': 'Test',
        'likes': 1,
        'liked': false,
      });
      await f.show(t, 'comments', {
        'episode': 'deep-cut/the-sound-of-an-empty-room',
      });
      await t.tap(find.byTooltip('Report comment'));
      await t.pumpAndSettle();
      await t.tap(find.text('Spam'));
      await t.pumpAndSettle();
      expect(f.posts.single, {
        'action': 'report',
        'kind': 'comment',
        'ref': 3,
        'reason': 'Spam',
      });
    },
  );
}
