import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_queue_order.dart';

/// The list and the handle use the same breakpoints. A fast flick moves by
/// one stop, while a slow drag settles according to how far it travelled.
enum QueueStop { closed, compact, expanded }

const compactQueue = .64;
QueueStop settleQueue(
  double fraction,
  double velocity, {
  required bool wasExpanded,
}) {
  if (fraction < .42) return QueueStop.closed;
  if (velocity < -500) return QueueStop.expanded;
  if (velocity > 500) return wasExpanded ? QueueStop.compact : QueueStop.closed;
  return fraction >= .81 ? QueueStop.expanded : QueueStop.compact;
}

bool shouldMinimize(double fraction, double velocity) =>
    velocity > 550 || (fraction > .24 && velocity > -350);

/// The page itself tracks the finger, including when the user reverses a pull.
/// Direct links without a preceding route still have an explicit close button.
class PlayerPage extends Page<void> {
  const PlayerPage({
    required super.key,
    required this.child,
    required this.reduced,
  });
  final Widget child;
  final bool reduced;

  @override
  Route<void> createRoute(BuildContext context) => _PlayerRoute(this);
}

class _PlayerRoute extends PageRouteBuilder<void> {
  _PlayerRoute(PlayerPage page)
    : super(
        settings: page,
        fullscreenDialog: true,
        transitionDuration: page.reduced
            ? Duration.zero
            : const Duration(milliseconds: 360),
        reverseTransitionDuration: page.reduced
            ? Duration.zero
            : const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => page.child,
      );

  // Keep the same position when settling a partially dragged page.
  double? _pull;

  void beginPull() {
    if (!isCurrent || isFirst || !animation!.isCompleted) return;
    _pull = 0;
  }

  void drag(double delta) {
    if (_pull == null || !isCurrent) return;
    _pull = (_pull! + delta).clamp(0, .98);
    // Invert the entrance curve to maintain 1:1 travel with a finger.
    controller!.value = 1 - math.pow(_pull!, 1 / 3).toDouble();
  }

  void finish(double velocity, {bool cancelled = false}) {
    final amount = _pull;
    _pull = null;
    if (amount == null || !isCurrent) return;
    if (!cancelled && shouldMinimize(amount, velocity)) {
      navigator!.pop();
    } else {
      controller!.animateTo(1, duration: const Duration(milliseconds: 220));
    }
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, page) {
        final remaining = 1 - animation.value;
        final progress = remaining * remaining * remaining;
        return FractionalTranslation(
          translation: Offset(0, progress),
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular((progress * 170).clamp(0, 22)),
            ),
            child: page,
          ),
        );
      },
    );
  }
}

class PlayerPull extends StatelessWidget {
  const PlayerPull({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route is! _PlayerRoute) return child;
    if (MediaQuery.disableAnimationsOf(context)) {
      return GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 500 && context.canPop()) context.pop();
        },
        child: child,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: (_) => route.beginPull(),
      onVerticalDragUpdate: (event) =>
          route.drag(event.delta.dy / MediaQuery.sizeOf(context).height),
      onVerticalDragCancel: () => route.finish(0, cancelled: true),
      onVerticalDragEnd: (event) =>
          route.finish(event.velocity.pixelsPerSecond.dy),
      child: child,
    );
  }
}

CustomTransitionPage<void> playerSheet(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  bool overlay = false,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    opaque: !overlay,
    barrierColor: overlay ? const Color(0x95000000) : null,
    transitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 320),
    reverseTransitionDuration: reduced
        ? Duration.zero
        : const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      return SlideTransition(
        position: animation.drive(
          Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        ),
        child: child,
      );
    },
    child: child,
  );
}

class TrackChange extends ConsumerStatefulWidget {
  const TrackChange({super.key, required this.track, required this.child});
  final String track;
  final Widget child;

  @override
  ConsumerState<TrackChange> createState() => _TrackChangeState();
}

class _TrackChangeState extends ConsumerState<TrackChange> {
  double direction = 1;

  @override
  void didUpdateWidget(TrackChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track == widget.track) return;
    final order = ref.read(previewQueueOrderProvider);
    direction =
        order.destination(oldWidget.track, 1)?.id != widget.track &&
            order.indexOfId(oldWidget.track) > order.indexOfId(widget.track)
        ? -1
        : 1;
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 290),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final entering = child.key == ValueKey(widget.track);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: Offset((entering ? 1 : -1) * direction * .28, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(key: ValueKey(widget.track), child: widget.child),
      ),
    );
  }
}

class PlayerAction extends StatelessWidget {
  const PlayerAction({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 210),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: KeyedSubtree(key: ValueKey(active), child: child),
    );
  }
}
