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
import 'package:sidewave/features/account/controls.dart';

void main() {
  late AccountController account;
  late List<Json> actions;
  var online = true;
  setUp(() {
    online = true;
    actions = [];
    account =
        AccountController(
            AccountApi(
              secure: false,
              origin: Uri.parse('http://localhost:8080'),
              client: MockClient((req) async {
                final action = jsonDecode(req.body) as Json;
                actions.add(action);
                if (!online) throw http.ClientException('offline');
                if (req.url.path.endsWith('privacy')) {
                  expect(req.headers['X-Sidewave-Account'], '7');
                }
                return http.Response('{"deleted":true}', 200);
              }),
            ),
            LocalStore(null),
          )
          ..userId = 7
          ..email = 'ari@example.test';
  });
  tearDown(() => account.dispose());

  Future<void> show(
    WidgetTester t,
    Widget page, {
    double scale = 1,
    Size size = const Size(393, 852),
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        overrides: [accountProvider.overrideWithValue(account)],
        child: MaterialApp(
          theme: sidewaveTheme().copyWith(platform: TargetPlatform.iOS),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'account screens label interactive targets and meet iOS tap sizes',
    (t) async {
      for (final page in [
        const PrivacyPage('privacy'),
        const PrivacyPage('privacy/export'),
        const PrivacyPage('privacy/delete'),
        const RecoveryPage(),
        const DeletedPage(cleanup: true),
      ]) {
        await show(t, KeyedSubtree(key: UniqueKey(), child: page));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      }
    },
  );
  testWidgets(
    'all controls remain reachable on small screens with large text',
    (t) async {
      for (final (page, last) in <(Widget, String)>[
        (const RecoveryPage(), 'Send code'),
        (const PrivacyPage('privacy'), 'Delete account'),
        (const PrivacyPage('privacy/export'), 'Export JSON'),
        (const PrivacyPage('privacy/delete'), 'Keep my account'),
        (const DeletedPage(cleanup: true), 'Continue as guest'),
      ]) {
        await show(
          t,
          KeyedSubtree(key: UniqueKey(), child: page),
          scale: 1.65,
          size: const Size(320, 568),
        );
        await t.scrollUntilVisible(
          find.text(last),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(find.text(last).hitTestable(), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'recovery validates before requesting, allows resending and clears the code',
    (t) async {
      await show(t, const RecoveryPage());
      await t.tap(find.text('Send code'));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(actions, isEmpty);
      await t.enterText(find.byType(TextField), 'ari@example.test');
      await t.tap(find.text('Send code'));
      await t.pumpAndSettle();
      expect(find.text('Check your email'), findsOneWidget);
      await t.tap(find.text('Update password'));
      await t.pumpAndSettle();
      expect(actions.length, 1);
      await t.tap(find.text('Resend code'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'abcdef123456');
      await t.enterText(find.byType(TextField).last, 'sample only');
      await t.tap(find.text('Update password'));
      await t.pumpAndSettle();
      expect(actions.map((a) => a['action']), ['request', 'request', 'reset']);
      expect(actions.last['code'], 'ABCDEF123456');
      expect(find.text('Password updated'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    },
  );
  testWidgets('export requires a password and handles offline failure', (
    t,
  ) async {
    online = false;
    await show(t, const PrivacyPage('privacy/export'));
    await t.tap(find.text('Export JSON'));
    await t.pumpAndSettle();
    expect(actions, isEmpty);
    expect(find.text('Enter your current password.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'sample only');
    await t.tap(find.text('Export JSON'));
    await t.pumpAndSettle();
    expect(actions.single['action'], 'export');
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(account.userId, 7);
  });
  testWidgets(
    'delete is disabled until both fields match, then cancel makes no request',
    (t) async {
      await show(
        t,
        const PrivacyPage('privacy/delete'),
        size: const Size(430, 1030),
      );
      final remove = find.widgetWithText(FilledButton, 'Delete account');
      expect(t.widget<FilledButton>(remove).onPressed, isNull);
      await t.enterText(find.byType(TextField).first, 'sample only');
      await t.enterText(find.byType(TextField).last, 'delete');
      await t.pump();
      expect(t.widget<FilledButton>(remove).onPressed, isNull);
      await t.enterText(find.byType(TextField).last, 'DELETE');
      await t.pump();
      await t.tap(remove);
      await t.pumpAndSettle();
      expect(find.text('Delete permanently'), findsOneWidget);
      await t.tap(find.widgetWithText(ListTile, 'Keep my account'));
      await t.pumpAndSettle();
      expect(actions, isEmpty);
      expect(account.userId, 7);
    },
  );
  test(
    'offline cleanup failure returns to guest with removal instructions',
    () async {
      await account.deleteAccount('sample only', 'DELETE', () async => false);
      expect(account.userId, isNull);
      expect(account.nextRoute, '/deleted?cleanup=1');
    },
  );
}
