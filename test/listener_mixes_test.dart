import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/core/theme/sidewave_theme.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/community/listener_mixes.dart';
import 'package:sidewave/features/catalog/music_catalog.dart';

import 'mixes_fixture.dart';

void main() {
  late MixFixture api;
  late AccountController account;
  setUp(() {
    api = MixFixture();
    account = AccountController(api, LocalStore(null))..userId = 3;
  });
  tearDown(() => account.dispose());
  Future<void> show(
    WidgetTester t,
    String page, [
    Map<String, String> params = const {},
  ]) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          accountProvider.overrideWithValue(account),
          musicProvider.overrideWithValue(MusicCatalog.expanded),
        ],
        child: MaterialApp(
          theme: sidewaveTheme(),
          home: ListenerMixPage(page, params),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> hit(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  test(
    'mix playback keeps original order while excluding unavailable tracks',
    () {
      expect(
        mixTracks({
          'tracks': ['slow-motion', 'missing', 'violet-skies'],
        }, MusicCatalog.expanded.tracks).map((r) => r.id),
        ['slow-motion', 'violet-skies'],
      );
    },
  );
  testWidgets('guest sees no listener data', (t) async {
    account.userId = null;
    await show(t, 'discover');
    expect(find.text('Sign in'), findsOneWidget);
    expect(api.requests, isEmpty);
  });
  testWidgets(
    'discover filters use a debounced query and reset on tab change',
    (t) async {
      await show(t, 'discover');
      await t.enterText(find.byType(TextField), 'Night');
      await t.pump(const Duration(milliseconds: 310));
      await t.pumpAndSettle();
      expect(find.text('Night bus'), findsOneWidget);
      expect(find.text('Window seat'), findsNothing);
      await hit(t, find.text('Liked'));
      expect(api.requests.last['mode'], 'liked');
      expect(find.text('Window seat'), findsOneWidget);
    },
  );
  testWidgets('hearts are reversible and carry the displayed revision', (
    t,
  ) async {
    await show(t, 'mix', {'who': '7'});
    await hit(t, find.byTooltip('Unlike mix'));
    expect(api.requests.firstWhere((r) => r['action'] == 'heart'), {
      'action': 'heart',
      'revision': 2,
      'who': 7,
      'liked': false,
    });
    expect(find.byTooltip('Like mix'), findsOneWidget);
  });
  testWidgets('track picker and publication require an explicit confirmation', (
    t,
  ) async {
    await show(t, 'edit');
    await hit(t, find.text('Choose songs'));
    await hit(t, find.text('Violet Skies'));
    await hit(t, find.text('Done'));
    expect(find.text('3 of 12 songs'), findsOneWidget);
    await hit(t, find.text('Save changes'));
    await hit(t, find.text('Keep editing'));
    expect(api.requests.where((r) => r['action'] == 'publish'), isEmpty);
  });
  testWidgets('a pending invite can be declined without joining', (t) async {
    await show(t, 'invites');
    await hit(t, find.text('Decline'));
    expect(find.text('No pending invites'), findsOneWidget);
    expect(
      api.requests.firstWhere((r) => r['action'] == 'respond')['decision'],
      'decline',
    );
  });
  testWidgets('direct invitation targets only the chosen listener and role', (
    t,
  ) async {
    await show(t, 'friends', {'playlist': 'demo'});
    await hit(t, find.byTooltip('Invite Uma Rivera'));
    await hit(t, find.text('Editor · Can change tracks and title'));
    expect(api.requests.firstWhere((r) => r['action'] == 'invite'), {
      'action': 'invite',
      'who': 7,
      'playlist': 'demo',
      'role': 'editor',
    });
  });
}
