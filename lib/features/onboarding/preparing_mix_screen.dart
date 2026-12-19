import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import 'listening_preferences.dart';

class PreparingMixScreen extends StatelessWidget {
  const PreparingMixScreen({
    super.key,
    required this.picks,
    required this.onComplete,
  });

  final List<Preference> picks;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PicksArtwork(picks: picks),
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      'Preparing your mix',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'We’re using your picks to personalize Home.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: SidewaveColors.muted),
                  ),
                  const SizedBox(height: 24),

                  const SizedBox(height: 22),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.08, end: 1),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOutCubic,
                    onEnd: onComplete,
                    builder: (context, progress, child) => ExcludeSemantics(
                      child: SizedBox(
                        width: 244,
                        child: LinearProgressIndicator(
                          value: progress,
                          color: SidewaveColors.highlight,
                          backgroundColor: SidewaveColors.line,
                          borderRadius: BorderRadius.circular(4),
                          minHeight: 5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PicksArtwork extends StatelessWidget {
  const PicksArtwork({super.key, required this.picks});

  final List<Preference> picks;

  @override
  Widget build(BuildContext context) {
    const coverSize = 62.0;
    const coverStep = 41.0;
    return ExcludeSemantics(
      child: SizedBox(
        width: coverSize + (picks.length - 1) * coverStep,
        height: coverSize,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (index, pick) in picks.indexed)
              PositionedDirectional(
                start: index * coverStep,
                child: Transform.rotate(
                  angle: (index - (picks.length - 1) / 2) * .17,
                  child: SizedBox.square(
                    dimension: coverSize,
                    child: RecordArt(
                      color: pick.color,
                      artist: pick.name,
                      radius: podcasts.contains(pick) ? 6 : 44,
                      initials: pick.initials,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
