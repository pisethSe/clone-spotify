import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/core/theme/sidewave_theme.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/community/message_media.dart';
import 'package:sidewave/features/community/notifications.dart';
import 'package:sidewave/features/community/social_page.dart';
import 'package:sidewave/features/library/playlists.dart';
import 'package:sidewave/features/together/room_page.dart';

import 'messages_fixture.dart';

void main() {
  late MessagesFixture api;
  late AccountController account;
  late LocalStore store;
  setUp(() {
    api = MessagesFixture();
    store = LocalStore(null);
    account = AccountController(api, store)..userId = 3;
  });
  tearDown(() => account.dispose());
  Future<void> show(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          accountProvider.overrideWithValue(account),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(theme: sidewaveTheme(), home: child),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> hit(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  const chat = SocialPage('chat', {'who': '7'});
  testWidgets(
    'music card sends without forcing caption text and keeps its recipient',
    (t) async {
      await show(t, chat);
      await hit(t, find.byTooltip('Share music'));
      await hit(t, find.text('Song'));
      await hit(t, find.textContaining('Violet Skies ·'));
      expect(find.byTooltip('Remove attachment'), findsOneWidget);
      await hit(t, find.byTooltip('Send'));
      final last = api.sent.first;
      expect(last['who'], 7);
      expect(last['attachment'], {'type': 'song', 'id': 'violet-skies'});
      expect(last['body'], 'Shared song · Violet Skies');
      expect(find.byTooltip('Remove attachment'), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('removing a session attachment preserves the typed message', (
    t,
  ) async {
    await show(t, chat);
    await t.enterText(find.byType(TextField), 'Keep this');
    await hit(t, find.byTooltip('Share music'));
    await hit(t, find.text('Listening session').last);
    await hit(t, find.byTooltip('Remove attachment'));
    await hit(t, find.byTooltip('Send'));
    expect(api.sent.single['body'], 'Keep this');
    expect(api.sent.single.containsKey('attachment'), false);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('a playlist message creates a separate library copy in order', (
    t,
  ) async {
    await show(t, chat);
    final scope = ProviderScope.containerOf(t.element(find.byType(SocialPage)));
    await hit(t, find.byType(AttachmentCard).last);
    await hit(t, find.text('Save a copy'));
    final list = scope.read(playlistsProvider).single;
    expect(list.name, 'After hours');
    expect(list.releaseIds, MessagesFixture.shared['tracks']);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'activity filters select invitations and mark-all uses the newest ID',
    (t) async {
      await show(t, const SocialPage('notifications', {}));
      await hit(t, find.text('Invites'));
      expect(find.textContaining('Noah Bell invited'), findsOneWidget);
      expect(find.textContaining('Uma Rivera shared'), findsNothing);
      await hit(t, find.text('Mark all read'));
      expect(api.actions.single, {'action': 'seen', 'through': 80});
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('category switches preserve independent choices', (t) async {
    await show(t, const NotificationSettingsPage());
    await hit(t, find.text('Listening invitations'));
    expect(api.muted, {'discussion', 'parties'});
    await hit(t, find.text('Allow notifications'));
    expect(api.enabled, isFalse);
    expect(api.muted, {'discussion', 'parties'});
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'an invitation requires explicit action and sends only the message reference',
    (t) async {
      await show(t, const RoomPage(invitation: 52));
      expect(api.actions, [
        {'action': 'sync'},
      ]);
      await hit(t, find.text('Join invited session'));
      expect(api.actions.last, {'action': 'redeem', 'message': 52});
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('home badge combines activity and personal unread counts', (
    t,
  ) async {
    await show(t, const Scaffold(body: MessageButton()));
    expect(find.text('3'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
