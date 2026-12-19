import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/core/theme/sidewave_theme.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/together/friend_activity.dart';
import 'package:sidewave/features/together/room.dart';
import 'package:sidewave/features/together/room_page.dart';

import 'party_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AccountController account;
  late PartyFixture api;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    api = PartyFixture()..live = true;
    account = AccountController(
      api,
      LocalStore(await SharedPreferences.getInstance()),
    )..userId = 3;
  });
  tearDown(() => account.dispose());
  Future<void> show(WidgetTester t, Widget child) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [accountProvider.overrideWithValue(account)],
        child: MaterialApp(theme: sidewaveTheme(), home: child),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        150,
        scrollable: find.byType(Scrollable).first,
      );
    }
    if (f.hitTestable().evaluate().isEmpty) {
      await t.ensureVisible(f);
    }
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test(
    'room reactions and invitations are independent of the host revision',
    () async {
      final room = Room(account);
      await room.sync();
      await room.act('react', {'reaction': 'clap'});
      expect(api.actions.last, {
        'room': 'demo',
        'action': 'react',
        'reaction': 'clap',
      });
      await room.act('moveNext', {'index': 2});
      expect(api.actions.last, {
        'room': 'demo',
        'action': 'moveNext',
        'revision': 3,
        'index': 2,
      });
      room.dispose();
    },
  );
  testWidgets('a listener can vote and accept without any host controls', (
    t,
  ) async {
    api.guest = true;
    await show(t, const RoomPage());
    expect(find.byTooltip('Play session'), findsNothing);
    await tap(t, find.text('Accept'));
    expect(
      api.actions,
      contains(equals({'action': 'accept', 'offer': 'after', 'room': 'demo'})),
    );
    expect(find.text('Playlist invitation'), findsNothing);
    await tap(t, find.text('Queue'));
    expect(find.byTooltip('Options for Glass Hours'), findsNothing);
    await tap(t, find.byTooltip('Vote for The Long Way'));
    expect(
      api.actions,
      contains(equals({'action': 'vote', 'entry': '1', 'room': 'demo'})),
    );
    expect(find.byTooltip('Remove vote for The Long Way'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'the host can promote a song and invite viewers after naming the playlist',
    (t) async {
      await show(t, const RoomPage());
      await tap(t, find.text('Queue'));
      await tap(t, find.byTooltip('Options for Glass Hours'));
      await tap(t, find.text('Play next'));
      expect(
        api.actions,
        contains(
          equals({
            'action': 'moveNext',
            'revision': 3,
            'room': 'demo',
            'index': 2,
          }),
        ),
      );
      await tap(t, find.text('Listeners'));
      await tap(t, find.text('Save and invite'));
      await t.enterText(find.byType(TextField), 'Road trip');
      await tap(t, find.text('Create'));
      await tap(t, find.text('Can view'));
      expect(
        api.actions,
        contains(
          equals({
            'action': 'invite',
            'name': 'Road trip',
            'role': 'viewer',
            'revision': 3,
            'room': 'demo',
          }),
        ),
      );
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'a listener can stop sharing and background refresh never changes consent',
    (t) async {
      await show(t, const FriendActivityPage());
      expect(find.text('Uma Rivera'), findsOneWidget);
      await tap(t, find.byWidgetPredicate((w) => w is Switch));
      expect(api.enabled, false);
      await t.pump(const Duration(seconds: 11));
      expect(api.actions.last, {'action': 'get'});
      expect(
        t.widget<Switch>(find.byWidgetPredicate((w) => w is Switch)).value,
        false,
      );
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('guest activity asks for sign-in without requesting a feed', (
    t,
  ) async {
    account.userId = null;
    await show(t, const FriendActivityPage());
    expect(find.text('Sign in'), findsOneWidget);
    expect(api.actions, isEmpty);
    await t.pumpWidget(const SizedBox());
  });
}
