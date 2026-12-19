import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) => _IntroPage(
    welcome: true,
    leading: const Text(
      'Sidewave',
      style: TextStyle(
        color: SidewaveColors.highlight,
        fontSize: 21,
        fontWeight: FontWeight.w800,
      ),
    ),
    art: const RecordArt(
      color: SidewaveColors.highlight,
      radius: 26,
      rotation: 0,
    ),
    title: 'Find your next favorite.',
    description: 'Pick the artists you love and make Home your own.',
    action: FilledButton(
      onPressed: () => context.push('/tour'),
      child: const Text('Get started'),
    ),
    alternate: TextButton(
      onPressed: () => context.push('/profile/start'),
      child: const Text('Skip the tour'),
    ),
  );
}

class TourPage extends StatelessWidget {
  const TourPage({super.key});

  @override
  Widget build(BuildContext context) => _IntroPage(
    leading: const Text(
      'A quick tour',
      style: TextStyle(
        color: SidewaveColors.highlight,
        fontWeight: FontWeight.w700,
      ),
    ),
    art: const RecordArt(color: SidewaveColors.gold, radius: 26, rotation: .18),
    title: 'Make it yours.',
    description: 'Home takes its cues from your favorite artists. Tap a sample to listen, or save a release to find it in Library.',
    action: FilledButton(
      onPressed: () => context.push('/profile/start'),
      child: const Text('Continue'),
    ),
    alternate: TextButton(
      onPressed: () =>
          context.canPop() ? context.pop() : context.go('/welcome'),
      child: const Text('Back'),
    ),
  );
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    this.welcome = false,
    required this.leading,
    required this.art,
    required this.title,
    required this.description,
    required this.action,
    required this.alternate,
  });

  final bool welcome;
  final Widget leading;
  final Widget art;
  final String title;
  final String description;
  final Widget action;
  final Widget alternate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = (box.maxHeight / 852).clamp(.61, 1.0);
            final disc = 214 * scale;
            return ListView(
              padding: EdgeInsets.fromLTRB(20, 96 * scale, 20, 20),
              children: [
                Center(child: leading),
                SizedBox(height: 46 * scale),
                Center(
                  child: SizedBox.square(dimension: disc, child: art),
                ),
                SizedBox(height: 39 * scale),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.14,
                      letterSpacing: -1.05,
                    ),
                  ),
                ),
                SizedBox(height: 24 * scale),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Text(
                    description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: SidewaveColors.muted,
                      height: 1.34,
                    ),
                  ),
                ),
                SizedBox(height: (welcome ? 83 : 56) * scale),
                action,
                const SizedBox(height: 10),
                alternate,
                if (welcome)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => context.push('/signup'),
                        child: const Text('Create account'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/login'),
                        child: const Text('Sign in'),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
