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
import 'package:sidewave/features/subscriptions/membership.dart';
import 'package:sidewave/features/subscriptions/membership_page.dart';

const receipt = {'token': 'one', 'id': '9', 'jws': 'signed'};

class TestStore extends AppleStore {
  final calls = <String>[];
  Map result = receipt;
  List<Map> receipts = [];
  void Function(Map)? update;
  @override
  bool get supported => true;
  @override
  void listen(void Function(Map value)? onUpdate) {
    update = onUpdate;
  }

  @override
  Future<dynamic> call(String name, [Map<String, String>? args]) async {
    calls.add(name);
    switch (name) {
      case 'purchase':
        expect(args, {
          'product': 'individual',
          'token': 'one',
          'price': '€7.99',
          'mode': 'Sandbox',
        });
        return result;
      case 'products':
        return {'individual': '€7.99', 'duo': '€10.99'};
      case 'finish':
        expect(args, {'token': 'one', 'id': '9'});
        return null;
      case 'restore':
      case 'pending':
        return receipts;
      default:
        return null;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Membership member;
  late TestStore apple;
  late String mode, plan;
  late bool deny;
  setUp(() {
    apple = TestStore();
    mode = 'Sandbox';
    plan = 'Free';
    deny = false;
    final api = AccountApi(
      origin: Uri.parse('http://localhost:8880'),
      secure: false,
      client: MockClient((req) async {
        expect(req.headers['X-Sidewave-Account'], '8');
        expect(req.url.path, '/_api/account/membership');
        if (req.method == 'POST') {
          final body = jsonDecode(req.body);
          apple.calls.add(body['action']);
          if (deny) return http.Response('{"error":"Purchase rejected."}', 403);
          if (body['action'] == 'verify') {
            expect(body['transaction'], 'signed');
            plan = 'Individual';
          } else if (body['action'] == 'purchase') {
            plan = body['plan'];
          }
        }
        return http.Response(
          jsonEncode({
            'accountToken': 'one',
            'mode': mode,
            'plan': plan,
            'access': plan != 'Free',
            'products': {'Individual': 'individual', 'Duo': 'duo'},
            'history': [],
            'pair': null,
            'renews': true,
            'until': DateTime.utc(2030, 7, 6).toIso8601String(),
            'status': plan == 'Free' ? 'free' : 'active',
          }),
          200,
        );
      }),
    );
    final account = AccountController(api, LocalStore(null))..userId = 8;
    member = Membership(account, apple: apple);
  });
  tearDown(() {
    member.dispose();
    expect(apple.update, isNull);
  });
  test('prices come from StoreKit, verification precedes finish', () async {
    expect(await member.refresh(), isTrue);
    expect(member.price('Individual'), '€7.99');
    expect(await member.purchase('Individual'), isTrue);
    expect(apple.calls, ['products', 'purchase', 'verify', 'finish']);
    expect(member.access, isTrue);
  });
  test('canceled and pending orders never grant access', () async {
    await member.refresh();
    for (final status in ['pending', 'cancelled']) {
      apple.result = {'status': status};
      expect(await member.purchase('Individual'), isFalse);
      expect(member.access, isFalse);
      expect(member.message, isNotNull);
    }
    expect(apple.calls, ['products', 'purchase', 'purchase']);
  });
  test('rejected receipt stays unfinished and retries on restart', () async {
    await member.refresh();
    deny = true;
    expect(await member.purchase('Individual'), isFalse);
    expect(member.message, 'Purchase rejected.');
    expect(member.access, isFalse);
    expect(apple.calls, isNot(contains('finish')));
    apple.receipts = [receipt];
    deny = false;
    await member.refresh(sync: true);
    expect(apple.calls.sublist(3), ['pending', 'verify', 'finish', 'products']);
    expect(member.access, isTrue);
  });
  test(
    'explicit restore skips another account and restores owned receipts',
    () async {
      apple.receipts = [
        {...receipt, 'token': 'two'},
      ];
      await member.restore();
      expect(member.message, contains('account that purchased'));
      expect(apple.calls, ['restore']);
      apple.receipts.add(receipt);
      await member.restore();
      expect(apple.calls, ['restore', 'restore', 'verify', 'finish']);
      expect(member.access, isTrue);
      plan = 'Free';
      await expectLater(member.checkPlayback(), throwsA(isA<ApiFailure>()));
    },
  );
  test('approved StoreKit update delivered while idle', () async {
    await member.refresh();
    apple.update!({...receipt, 'token': 'two'});
    apple.update!(receipt);
    await Future<void>.delayed(Duration.zero);
    expect(member.access, isTrue);
    expect(apple.calls, ['products', 'verify', 'finish']);
  });
  test('disabled server does not contact StoreKit or allow checkout', () async {
    mode = 'Disabled';
    await member.refresh(sync: true);
    expect(await member.purchase('Individual'), isFalse);
    expect(member.access, isFalse);
    expect(apple.calls, isEmpty);
  });
  testWidgets('no-charge plan picker and Duo controls fit a compact iPhone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    mode = 'Demo';
    Future<void> show(String view) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [membershipProvider.overrideWithValue(member)],
          child: MaterialApp(
            theme: sidewaveTheme(),
            home: MembershipPage(view, key: ValueKey(view)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('NO CHARGES'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await show('plans');
    expect(find.text('Start Individual demo'), findsOneWidget);
    expect(await member.purchase('Duo'), isTrue);
    await tester.pumpAndSettle();
    await show('membership');
    expect(find.text('Invite a listener'), findsOneWidget);
    await show('confirmed');
    expect(find.text('Welcome to Plus'), findsOneWidget);
    await show('plus');
    expect(find.text('Night Garden'), findsOneWidget);
    expect(apple.calls, ['purchase']);
    await tester.pumpWidget(const SizedBox());
  });
}
