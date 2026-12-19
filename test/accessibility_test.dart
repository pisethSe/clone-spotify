import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:sidewave/features/player/player_motion.dart';
import 'package:sidewave/core/widgets/record_art.dart';

import 'sidewave_flow_test.dart' show launch, openScreen;

void scaled(
  WidgetTester t,
  double scale, {
  double top = 20,
  double bottom = 0,
}) {
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final padding = FakeViewPadding(top: top, bottom: bottom);
  t.view.padding = padding;
  t.view.viewPadding = padding;
  addTearDown(t.view.resetPadding);
  addTearDown(t.view.resetViewPadding);
}

void main() {
  for (final size in [const Size(320, 568), const Size(393, 852)]) {
    testWidgets('Search keeps focus with the keyboard on $size', (t) async {
      scaled(t, 1.5);
      await launch(t, size: size);
      await t.ensureVisible(find.byType(TextField));
      await t.showKeyboard(find.byType(TextField));
      t.view.viewInsets = FakeViewPadding(bottom: size.height * .48);
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isTrue);
      await t.enterText(find.byType(TextField), 'nov');
      await t.pumpAndSettle();
      expect(find.text('Nova Lane'), findsOneWidget);
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Nova Lane'));
      await t.pumpAndSettle();
      await t.tap(find.text('Nova Lane'));
      await t.pumpAndSettle();
      expect(
        t
            .getSemantics(find.text('Nova Lane'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
    });
  }
  testWidgets('Large text keeps the complete player controls on screen', (
    t,
  ) async {
    scaled(t, 1.75);
    await openScreen(
      t,
      '/now-playing',
      seed: {
        'sidewave.playback.v1': '{"releaseId":"violet-skies","positionMs":0}',
      },
    );
    for (final label in [
      'Shuffle',
      'Play sample',
      'Repeat off',
      'Share release',
    ]) {
      final target = find.byTooltip(label);
      expect(target.hitTestable(), findsOneWidget, reason: label);
      expect(t.getRect(target).bottom, lessThanOrEqualTo(568));
    }
    await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
  });
  testWidgets('Reduced motion disables cover transitions and setup animation', (
    t,
  ) async {
    await openScreen(
      t,
      '/now-playing',
      size: const Size(393, 852),
      seed: {
        'sidewave.playback.v1': '{"releaseId":"violet-skies","positionMs":0}',
        'sidewave.profile.v1': '{"onboarded":true,"reduceMotion":true}',
      },
    );
    final cover = find.byType(TrackChange);
    expect(cover, findsOneWidget);
    expect(
      find.descendant(of: cover, matching: find.byType(RecordArt)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: cover, matching: find.byType(AnimatedSwitcher)),
      findsNothing,
    );
    final scale = find.ancestor(
      of: cover,
      matching: find.byType(AnimatedScale),
    );
    expect(t.widget<AnimatedScale>(scale).duration, Duration.zero);
    GoRouter.of(t.element(find.byType(Scaffold).first)).go('/setup');
    await t.pumpAndSettle();
    expect(
      t
          .widgetList<AnimatedScale>(find.byType(AnimatedScale))
          .every((e) => e.duration == Duration.zero),
      isTrue,
    );
  });
  testWidgets('Home and the mini player expose named iOS tap targets', (
    t,
  ) async {
    scaled(t, 1.5, top: 59, bottom: 34);
    await openScreen(
      t,
      '/home',
      size: const Size(393, 852),
      seed: {
        'sidewave.playback.v1': '{"releaseId":"violet-skies","positionMs":0}',
      },
    );
    expect(find.bySemanticsLabel(RegExp('Open Now Playing')), findsOneWidget);
    await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
  });
}
