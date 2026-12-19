import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/core/theme/sidewave_theme.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/account/api.dart';
import 'package:sidewave/features/studio/capture.dart';
import 'package:sidewave/features/studio/clip_api.dart';
import 'package:sidewave/features/studio/creator_studio.dart';

class StudioFixture {
  final clip = <String, dynamic>{
    'id': 14,
    'owner': 9,
    'revision': 1,
    'state': 'draft',
    'title': 'Untitled clip',
    'durationMs': 6300,
    'kind': 'audio',
    'art': 3,
    'caption': '',
    'sticker': '',
    'audience': 'private',
    'handle': 'wave',
  };
  final sent = <Json>[];
  final gets = <String>[];
  bool admin = false, stale = false;
  late final account = AccountController(
    AccountApi(
      secure: false,
      client: MockClient(handle),
      origin: Uri.parse('http://localhost:8080'),
    ),
    LocalStore(null),
  )..userId = 9;
  Future<http.Response> handle(http.Request req) async {
    expect(req.headers['X-Sidewave-Account'], '9');
    http.Response result(Json data, [int code = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(data)), code);
    if (req.method == 'GET') {
      final view = req.url.queryParameters['view']!;
      gets.add(view);
      return result({
        'clip': clip,
        'community': true,
        'admin': admin,
        'rows': view == 'mine' ? [clip] : [],
      });
    }
    if (req.url.path.endsWith('upload')) {
      expect(req.headers['content-type'], 'application/octet-stream');
      expect(req.url.queryParameters['nonce'], 'take-key');
      expect(req.bodyBytes, [0, 1, 234, 255]);
      return result({'id': 14});
    }
    final change = jsonDecode(req.body) as Json;
    sent.add(change);
    if (stale) return result({'error': 'Refresh your clip.'}, 409);
    if (change['action'] == 'publish') {
      clip.addAll(change);
      clip['state'] = 'published';
      clip['revision'] = 2;
    }
    return result({'ok': true});
  }

  Future<void> show(WidgetTester t, Widget child) async {
    addTearDown(account.dispose);
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        overrides: [accountProvider.overrideWithValue(account)],
        child: MaterialApp(theme: sidewaveTheme(), home: child),
      ),
    );
    await t.pumpAndSettle();
  }
}

Future<void> tap(WidgetTester t, String name) async {
  final match = find.text(name);
  if (match.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      match,
      150,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 10,
    );
  }
  await t.ensureVisible(match.last);
  await t.pumpAndSettle();
  await t.tap(match.last);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Returning through a replaced recorder route reloads the draft list',
    (t) async {
      final f = StudioFixture();
      await f.show(t, const CreatorStudio());
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Recorder')),
        ),
      );
      await t.pumpAndSettle();
      nav.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Editor')),
        ),
      );
      await t.pumpAndSettle();
      f.clip['title'] = 'Newly saved';
      nav.pop();
      await t.pumpAndSettle();
      expect(f.gets, ['mine', 'mine']);
      expect(find.text('Newly saved'), findsOneWidget);
    },
  );

  testWidgets(
    'Returning to a private draft restores trim, title, sticker and planned audience',
    (t) async {
      final f = StudioFixture();
      f.clip.addAll({
        'draftStart': 500,
        'draftEnd': 4300,
        'title': 'A saved take',
        'sticker': 'Live',
        'plannedAudience': 'followers',
      });
      await f.show(t, const CreatorStudio(id: 14));
      expect(find.byTooltip('Save draft edits'), findsOneWidget);
      expect(
        t.widget<RangeSlider>(find.byType(RangeSlider)).values,
        const RangeValues(500, 4300),
      );
      expect(find.text('Live'), findsOneWidget);
      await tap(t, 'Style clip');
      await tap(t, 'Review clip');
      expect(
        t.widget<TextField>(find.byType(TextField).first).controller!.text,
        'A saved take',
      );
      await t.scrollUntilVisible(
        find.text('Followers only'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Followers only'), findsOneWidget);
      expect(f.sent, isEmpty);
    },
  );

  test('Binary takes preserve bytes, owner and retry identity', () async {
    final f = StudioFixture();
    addTearDown(f.account.dispose);
    final api = ClipApi(f.account);
    final take = XFile.fromData(
      Uint8List.fromList([0, 1, 234, 255]),
      name: 'audio.wav',
    );
    expect(await api.upload(take, 'take-key'), 14);
    expect(await api.upload(take, 'take-key'), 14);
    expect(
      api.address('play', 14, revision: 3, report: 4),
      'account/clips?view=play&id=14&revision=3&report=4',
    );
  });
  testWidgets(
    'Signed-in recorder starts idle without requesting camera or microphone access',
    (t) async {
      final f = StudioFixture();
      await f.show(t, const CapturePage('record'));
      await t.scrollUntilVisible(
        find.text('Choose a file'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Choose a file'), findsOneWidget);
      t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await t.pumpAndSettle();
      expect(find.text('Start recording'), findsOneWidget);
      await tap(t, 'Video');
      expect(find.text('Open camera'), findsOneWidget);
      expect(f.sent, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Studio separates personal drafts, the feed and administrator tools',
    (t) async {
      final f = StudioFixture();
      await f.show(t, const CreatorStudio());
      expect(find.text('Untitled clip'), findsOneWidget);
      expect(find.text('Reports'), findsNothing);
      await tap(t, 'Community');
      expect(f.gets, ['mine', 'feed']);
      expect(find.text('Untitled clip'), findsNothing);
      expect(find.text('Find your next listen'), findsOneWidget);
    },
  );
  testWidgets(
    'Trim, style and review do not publish until explicit confirmation',
    (t) async {
      final f = StudioFixture();
      await f.show(t, const CreatorStudio(id: 14));
      t.widget<RangeSlider>(find.byType(RangeSlider)).onChanged!(
        const RangeValues(400, 5000),
      );
      await t.pumpAndSettle();
      await tap(t, 'Style clip');
      await tap(t, 'First take');
      await tap(t, 'Review clip');
      await t.enterText(find.byType(TextField).first, 'First day');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Only me'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Only me'), findsOneWidget);
      await tap(t, 'Publish clip');
      expect(f.sent, isEmpty);
      await tap(t, 'Keep editing');
      expect(f.sent, isEmpty);
      await tap(t, 'Publish clip');
      await tap(t, 'Publish · Only me');
      expect(f.sent.single, {
        'action': 'publish',
        'id': 14,
        'revision': 1,
        'startMs': 400,
        'endMs': 5000,
        'title': 'First day',
        'sticker': 'First take',
        'caption': '',
        'art': 3,
        'audience': 'private',
      });
      expect(find.text('Your clip'), findsOneWidget);
    },
  );
  testWidgets('A stale audience update leaves the shown policy unchanged', (
    t,
  ) async {
    final f = StudioFixture()..stale = true;
    f.clip['state'] = 'published';
    await f.show(t, const CreatorStudio(id: 14));
    await tap(t, 'Who can listen?');
    await tap(t, 'Followers only');
    expect(f.sent, isEmpty);
    await tap(t, 'Update audience');
    expect(f.sent.single['revision'], 1);
    expect(find.text('Only me'), findsOneWidget);
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    expect(find.text('Reload clip'), findsOneWidget);
  });
  testWidgets(
    'Another creator’s clip offers reporting without delete or audience actions',
    (t) async {
      final f = StudioFixture();
      f.clip.addAll({
        'owner': 42,
        'state': 'published',
        'audience': 'community',
      });
      await f.show(t, const CreatorStudio(id: 14));
      expect(find.byTooltip('Delete clip'), findsNothing);
      expect(find.text('Who can listen?'), findsNothing);
      await tap(t, 'Report clip');
      await tap(t, 'Rights concern');
      expect(f.sent.single, {
        'action': 'report',
        'id': 14,
        'revision': 1,
        'reason': 'Rights concern',
      });
    },
  );
}
