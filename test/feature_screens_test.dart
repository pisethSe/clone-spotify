import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'sidewave_flow_test.dart' show openScreen;

void main() {
  testWidgets('New screen routes fit the compact layout', (tester) async {
    await openScreen(tester, '/home');
    final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
    for (final route in [
      '/home/messages',
      '/chat',
      '/library/person',
      '/library/listeners',
      '/library/listeners?tab=following',
      '/invite',
      '/mix',
      '/comments',
      '/rating',
      '/feedback',
      '/feedback-received',
      '/splash',
      '/signup',
      '/plans',
      '/plus',
      '/membership',
      '/confirmed',
      '/notifications',
      '/downloads',
      '/offline',
      '/activity',
      '/goal',
      '/widgets',
      '/story',
      '/video',
      '/scan',
      '/record',
      '/video-recorder',
      '/trim',
      '/style',
      '/upload',
      '/ask',
      '/calendar',
      '/devices',
      '/session',
      '/search',
      '/settings',
      '/search/events',
      '/home/artist/nova-lane',
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
      expect(
        find.textContaining('no routes for location'),
        findsNothing,
        reason: route,
      );
    }
  });
}
