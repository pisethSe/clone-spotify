import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preview_player.dart';

typedef SleepPlan = ({DateTime deadline, Duration duration});

final sleepTimerProvider = NotifierProvider<SleepTimer, SleepPlan?>(
  SleepTimer.new,
);

class SleepTimer extends Notifier<SleepPlan?> {
  Timer? _timer;

  @override
  SleepPlan? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void afterTrack() {
    _timer?.cancel();
    _timer = null;
    state = (deadline: DateTime.now(), duration: Duration.zero);
  }

  void extend() {
    final plan = state;
    if (plan == null || plan.duration == Duration.zero) return;
    final remaining = plan.deadline.difference(DateTime.now());
    start(
      (remaining.isNegative ? Duration.zero : remaining) +
          const Duration(minutes: 5),
    );
  }

  void start(Duration duration) {
    _timer?.cancel();
    state = (deadline: DateTime.now().add(duration), duration: duration);
    _timer = Timer(duration, _expire);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    state = null;
  }

  void _expire() {
    _timer = null;
    state = null;
    final preview = ref.container.read(previewPlayerProvider);
    if (preview == null) return;
    final player = ref.container.read(previewPlayerProvider.notifier);
    if (preview.status == PreviewStatus.loading) {
      unawaited(player.dismiss());
    } else if (preview.status == PreviewStatus.playing) {
      unawaited(player.toggle(preview.release));
    }
  }
}
