import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sidewave/core/storage/local_store.dart';
import 'package:sidewave/features/account/account.dart';
import 'package:sidewave/features/spoken/shelf.dart';
import 'package:sidewave/features/spoken/narration.dart';
import 'package:sidewave/features/spoken/player.dart';
import 'package:sidewave/features/podcasts/podcast_catalog.dart';
import 'package:sidewave/features/onboarding/listening_preferences.dart';

import 'sidewave_flow_test.dart' show openScreen, tapText;

void main() {
  final book = books.first;
  final t = book.parts.first;
  ProviderContainer container(AccountStore store) {
    final c = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('Every chapter and episode has a unique verified audio file with its own transcript', () {
    final ids = [
      for (final s in podcastCatalog)
        for (final e in s.episodes) e.id,
      for (final b in books)
        for (final t in b.parts) t.id,
    ];
    expect(ids, hasLength(23));
    expect(ids.toSet(), spokenParts.keys.toSet());
    expect(narrationData.keys.toSet(), ids.toSet());
    for (final p in spokenParts.values) {
      final bytes = File(p.asset).readAsBytesSync();
      expect(sha256.convert(bytes).toString(), p.sha);
      expect(p.ms, greaterThan(9000));
      expect(p.script, contains(p.title));
    }
  });
  test('Book progress, continuing and completion span multiple chapters', () {
    final c = container(AccountStore({}, 'Alex', () {}));
    final ctrl = c.read(shelfProvider.notifier);
    Shelf shelf() => c.read(shelfProvider);
    expect(book.resume(shelf()), t);
    ctrl.record(t, 6000);
    expect(shelf().ongoing, [t]);
    ctrl.record(t, t.ms, done: true);
    expect(shelf().ongoing, [t.next]);
    expect(shelf().resume(t), 0);
    ctrl.record(t.next!, 3000);
    expect(shelf().ongoing, [t.next]);
    expect(shelf().percent(book), inInclusiveRange(25, 50));
    ctrl.record(t.next!, 0, done: true);
    ctrl.record(book.parts.last, 0, done: true);
    expect(shelf().percent(book), 100);
    expect(shelf().ongoing, isEmpty);
    expect(book.resume(shelf()), t);
    expect(book.parts.last.next, isNull);
    ctrl.record(t, 2);
    expect(shelf().done(t), isFalse);
  });
  test('Positions, speed, books and bookmarks round trip per listener, without file paths', () {
    final a = AccountStore({}, 'A', () {});
    final c = container(a);
    final ctrl = c.read(shelfProvider.notifier);
    ctrl.record(t, 3135);
    ctrl.setSpeed(1.75);
    ctrl.toggleBook(book);
    expect(ctrl.mark(t, 2460), isTrue);
    expect(ctrl.mark(t, 2700), isFalse);
    expect(a.document()['spoken'], c.read(shelfProvider).json);
    final restored = container(AccountStore(a.document(), 'A', () {}));
    final value = restored.read(shelfProvider);
    expect(value.resume(t), 3135);
    expect(value.saved, [book.id]);
    expect(value.speed, 1.75);
    expect(value.marks.single.ms, 2000);
    expect(
      container(AccountStore({}, 'B', () {})).read(shelfProvider).marks,
      isEmpty,
    );
    ctrl.remove(value.marks.single);
    ctrl.toggleBook(book);
    expect(c.read(shelfProvider).marks, isEmpty);
    expect(c.read(shelfProvider).saved, isEmpty);
  });
  test('Invalid timestamps and unknown releases never escape the available catalog', () {
    final state = Shelf.read({
      'speed': 9,
      'progress': [
        {'id': t.id, 'ms': t.ms + 500},
        {'id': t.id, 'ms': 3},
        {'id': 'missing', 'ms': 100},
      ],
      'marks': [
        {'id': t.id, 'ms': -1},
        true,
      ],
    });
    expect(state.speed, 1);
    expect(state.progress, hasLength(1));
    expect(state.resume(t), t.ms - 1);
    expect(state.marks.single.ms, 0);
    expect(Shelf.read({'marks': 245}).marks, isEmpty);
  });
  testWidgets(
    'Explore audio, follow a podcast and view subscription episodes',
    (w) async {
      await openScreen(w, '/home/spoken', size: const Size(393, 852));
      final c = ProviderScope.containerOf(
        w.element(find.byType(NavigationBar)),
      );
      await w.tap(find.byTooltip('Follow The Quiet Hour'));
      await w.pumpAndSettle();
      expect(
        c.read(listeningPreferencesProvider).podcasts,
        contains('The Quiet Hour'),
      );
      await tapText(w, 'Following');
      expect(find.text('The repair counter'), findsOneWidget);
      await tapText(w, 'The repair counter');
      expect(find.byTooltip('Play episode'), findsOneWidget);
      expect(c.read(voiceProvider), isNull);
    },
  );
  testWidgets(
    'Save an audiobook, seek, mark, change speed and set an end timer',
    (w) async {
      await openScreen(
        w,
        '/home/spoken/book/last-ferry',
        size: const Size(393, 852),
      );
      final ctx = w.element(find.byType(NavigationBar));
      final c = ProviderScope.containerOf(ctx);
      final router = GoRouter.of(ctx);
      Future<void> tip(String name) async {
        final f = find.byTooltip(name);
        await w.ensureVisible(f);
        await w.tap(f);
        await w.pumpAndSettle();
      }

      await tip('Save book');
      expect(c.read(shelfProvider).saved, [book.id]);
      await tapText(w, '1. The crossing');
      await tip('Forward 15 seconds');
      await tip('Add bookmark');
      expect(c.read(shelfProvider).marks.single.ms, 15000);
      await tapText(w, '1×');
      await tapText(w, '1.5×');
      expect(c.read(shelfProvider).speed, 1.5);
      await tip('Sleep timer');
      await tapText(w, 'End of chapter');
      expect(c.read(bedtimeProvider.notifier).atEnd, isTrue);
      await tapText(w, 'Chapters');
      await tapText(w, '2. The seventh light');
      expect(find.text('The seventh light'), findsOneWidget);
      router.go('/home/spoken/bookmarks');
      await w.pumpAndSettle();
      await tip('Remove bookmark at 0:15');
      expect(c.read(shelfProvider).marks, isEmpty);
    },
  );
  testWidgets(
    'Cancel, replace and expire timed plans without starting playback',
    (w) async {
      final c = container(AccountStore({}, 'A', () {}));
      final timer = c.read(bedtimeProvider.notifier);
      timer.set(const Duration(seconds: 1));
      timer.set(Duration.zero);
      await w.pump(const Duration(seconds: 2));
      expect(timer.atEnd, isTrue);
      timer.set(null);
      expect(c.read(bedtimeProvider), isNull);
      timer.set(const Duration(seconds: 5));
      await w.pump(const Duration(seconds: 6));
      expect(c.read(bedtimeProvider), isNull);
      expect(c.read(voiceProvider), isNull);
    },
  );
  testWidgets('Missing deep links have clear empty states', (w) async {
    await openScreen(w, '/listen/unknown');
    expect(find.text('Sample unavailable'), findsOneWidget);
  });
}
