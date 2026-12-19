import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import 'sleep_timer.dart';

class SleepTimerPage extends ConsumerStatefulWidget {
  const SleepTimerPage({super.key});

  static const path = '/now-playing/queue/sleep-timer';

  @override
  ConsumerState<SleepTimerPage> createState() => _SleepTimerPageState();
}

class _SleepTimerPageState extends ConsumerState<SleepTimerPage> {
  static const _durations = [5, 10, 15, 30, 45, 60];
  var _minutes = 15;

  Future<void> customTime() async {
    var mins = _minutes;
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          scrollable: true,
          title: const Text('Custom timer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$mins min'),
              Slider(
                value: mins.toDouble(),
                min: 1,
                max: 120,
                divisions: 119,
                onChanged: (value) => set(() => mins = value.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, mins),
              child: const Text('Set timer'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      ref.read(sleepTimerProvider.notifier).start(Duration(minutes: result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(sleepTimerProvider);
    final timer = ref.read(sleepTimerProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go('/now-playing/queue'),
        ),
        title: const Text('Sleep timer'),
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Center(
                  child: plan == null
                      ? const _TimerDial()
                      : plan.duration == Duration.zero
                      ? const _TimerDial()
                      : _Countdown(key: ValueKey(plan.deadline), plan: plan),
                ),
                const SizedBox(height: 14),
                Text(
                  plan?.duration == Duration.zero
                      ? 'Playback will stop at the end of this track.'
                      : 'Pause audio when the timer ends.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
                const SizedBox(height: 24),
                if (plan == null) ...[
                  Semantics(
                    header: true,
                    child: Text(
                      'Duration',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final twoColumns =
                          MediaQuery.textScalerOf(context).scale(16) < 24;
                      final width = twoColumns
                          ? (constraints.maxWidth - 8) / 2
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final minutes in _durations)
                            SizedBox(
                              width: width,
                              child: ChoiceChip(
                                label: Center(child: Text('$minutes min')),
                                showCheckmark: false,
                                selected: _minutes == minutes,
                                onSelected: (_) =>
                                    setState(() => _minutes = minutes),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 15),
                  FilledButton(
                    onPressed: () => timer.start(Duration(minutes: _minutes)),
                    child: const Text('Start timer'),
                  ),
                  TextButton.icon(
                    onPressed: customTime,
                    icon: const Icon(Icons.schedule),
                    label: const Text('Custom timer'),
                  ),
                  TextButton.icon(
                    onPressed: timer.afterTrack,
                    icon: const Icon(Icons.last_page_rounded),
                    label: const Text('End of track'),
                  ),
                ] else ...[
                  if (plan.duration != Duration.zero)
                    TextButton.icon(
                      onPressed: timer.extend,
                      icon: const Icon(Icons.add),
                      label: const Text('Add 5 minutes'),
                    ),
                  OutlinedButton(
                    onPressed: timer.cancel,
                    child: const Text('Cancel timer'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Countdown extends StatefulWidget {
  const _Countdown({super.key, required this.plan});

  final SleepPlan plan;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  final _ticks = Stream<int>.periodic(
    const Duration(seconds: 1),
    (tick) => tick,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: _ticks,
    builder: (context, _) {
      final plan = widget.plan;
      final remaining = plan.deadline
          .difference(DateTime.now())
          .inMilliseconds
          .clamp(0, plan.duration.inMilliseconds);
      final seconds = (remaining / 1000).ceil();
      final mm = (seconds ~/ 60).toString().padLeft(2, '0');
      final ss = (seconds % 60).toString().padLeft(2, '0');
      return _TimerDial(
        progress: remaining / plan.duration.inMilliseconds,
        time: '$mm:$ss',
      );
    },
  );
}

class _TimerDial extends StatelessWidget {
  const _TimerDial({this.progress = 0, this.time});

  final double progress;
  final String? time;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: (MediaQuery.textScalerOf(context).scale(98)).clamp(154.0, 248.0),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0xFF3C2B4F), SidewaveColors.panel],
            ),
          ),
        ),
        ExcludeSemantics(
          child: CircularProgressIndicator(
            value: progress,
            strokeWidth: 4,
            color: SidewaveColors.highlight,
            backgroundColor: SidewaveColors.line,
          ),
        ),
        Center(
          child: time == null
              ? const Icon(
                  Icons.bedtime_outlined,
                  color: SidewaveColors.highlight,
                  size: 43,
                )
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          time!,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Remaining',
                          maxLines: 1,
                          style: TextStyle(color: SidewaveColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}
