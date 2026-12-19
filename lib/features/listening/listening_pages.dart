import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../../core/widgets/content_share_sheet.dart';
import '../../core/storage/local_store.dart';
import '../subscriptions/membership_page.dart';
import '../together/download_page.dart';
import '../community/social_page.dart';
import '../account/account.dart';
import '../catalog/catalog.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/artist_mark.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';

const plans = ['Free', 'Individual', 'Duo'];
const prices = [r'$0', r'$9.99', r'$13.99'];
const benefits = [
  'Sample previews and playlists',
  'Offline listening for one person',
  'Two accounts at the same address',
];

class ListeningDemo extends ChangeNotifier {
  int plan = 1, goal = 4, widgetSize = 1;
  bool alerts = false, added = false;
  final progress = [100, 100, 32, 0];
  final paused = <int>{};
  void change(VoidCallback update) {
    update();
    notifyListeners();
  }
}

final listeningDemo = Provider((ref) {
  final model = ListeningDemo();
  final value = ref.read(localStoreProvider).read('sidewave.goal.v1');
  if (value is int && [3, 4, 5, 7, 10].contains(value)) model.goal = value;
  ref.onDispose(model.dispose);
  return model;
});

class SplashView extends StatelessWidget {
  const SplashView({super.key});
  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff49395a), Color(0xff16121b)],
          stops: [0, .55],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.graphic_eq_rounded, size: 96, color: accent),
            SizedBox(height: 32),
            Text(
              'Sidewave',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 42,
                letterSpacing: -1.2,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ListeningPage extends ConsumerStatefulWidget {
  const ListeningPage(this.view, {super.key});
  final String view;
  @override
  ConsumerState<ListeningPage> createState() => _ListeningPageState();
}

class _ListeningPageState extends ConsumerState<ListeningPage> {
  late int selected = widget.view == 'plans'
      ? ref.read(listeningDemo).plan
      : widget.view == 'widgets'
      ? ref.read(listeningDemo).widgetSize
      : 0;
  void pick(int n) => setState(() => selected = n);
  void open(String route) => context.push('/$route');
  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    if ((account?.signedIn == true || account?.offlineOwner != null) &&
        ['downloads', 'offline'].contains(widget.view)) {
      return DownloadPage(account!.signedIn ? widget.view : 'offline');
    }
    if (const [
          'plans',
          'membership',
          'plus',
          'confirmed',
        ].contains(widget.view) &&
        ref.watch(accountProvider)?.signedIn == true) {
      return MembershipPage(widget.view);
    }
    if (widget.view == 'notifications' &&
        ref.watch(accountProvider)?.signedIn == true) {
      return const SocialPage('notifications', {});
    }
    final data = ref.watch(listeningDemo);
    return ListenableBuilder(
      listenable: data,
      builder: (_, _) => content(data),
    );
  }

  Widget content(ListeningDemo data) {
    final plan = data.plan;
    final show = podcastCatalog.firstWhere((s) => s.id == 'deep-cut');
    final amount = const [
      '12 hours 45 minutes',
      '48 hours 20 minutes',
      '536 hours 10 minutes',
    ][selected];
    switch (widget.view) {
      case 'signup':
        return FeaturePage(
          'Create account',
          [
            space(48),
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.graphic_eq, size: 56, color: accent),
            ),
            space(34),
            label('Keep your library in sync', size: 30),
            space(20),
            caption(
              'Use one profile to access your saved music and podcasts on all your devices.',
            ),
            space(64),
            primary('Continue with email', () => open('register')),
            space(16),
            primary(
              'Keep using a guest profile',
              () => open('profile/start'),
              secondary: true,
            ),
            space(25),
            TextButton(
              onPressed: () => open('login'),
              child: const Text('Already a member? Sign in'),
            ),
            caption('Your guest profile stays on this device.', center: true),
          ],
          fallback: '/welcome',
          tint: const Color(0xff3c284b),
        );
      case 'plans':
        return FeaturePage(
          'Choose a plan',
          [
            space(24),
            label('Listen your way', size: 31),
            space(15),
            caption('Monthly plans. Cancel anytime.'),
            space(40),
            for (final (i, name) in plans.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 17),
                child: Semantics(
                  selected: i == selected,
                  button: true,
                  child: InkWell(
                    onTap: () => pick(i),
                    borderRadius: BorderRadius.circular(17),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(
                          color: selected == i ? accent : tonal,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: label(
                                  name,
                                  size: 21,
                                  color: selected == i ? accent : null,
                                ),
                              ),
                              label(prices[i], size: 20),
                            ],
                          ),
                          space(22),
                          caption(benefits[i]),
                          space(9),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            caption('Preview only. No payment will be taken.', center: true),
          ],
          tint: const Color(0xff463450),
          bottom: primary('Continue with ${plans[selected]}', () {
            data.change(() => data.plan = selected);
            context.pushReplacement('/confirmed');
          }),
        );
      case 'plus':
        return FeaturePage(
          'Sidewave Plus',
          [
            space(14),
            sleeve(0, 169),
            space(32),
            label('Take your music with you', size: 26),
            space(24),
            featureRow(
              'Save music offline',
              art: badge(Icons.download_outlined),
            ),
            featureRow(
              'Listen without ads',
              art: badge(Icons.headphones_outlined),
            ),
            featureRow('Play in any order', art: badge(Icons.shuffle)),
            space(32),
            caption(r'Individual · $9.99 per month', center: true),
          ],
          bottom: primary('Choose plan', () => open('plans')),
          trailing: action('Close', Icons.close, () => back(context)),
          tint: const Color(0xff543261),
        );
      case 'membership':
        return FeaturePage('Membership', [
          space(22),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff63417f), Color(0xff2e1d40)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.workspace_premium_outlined,
                  color: accent,
                  size: 29,
                ),
                space(11),
                label(plans[plan], size: 28),
                space(24),
                caption(
                  plan == 0
                      ? 'No monthly payment'
                      : '${prices[plan]} monthly · Renews Jan 24',
                ),
                space(10),
              ],
            ),
          ),
          space(24),
          featureRow(
            'Payment method',
            detail: 'Apple Pay',
            art: badge(Icons.credit_card),
            tap: () => choose(context, 'Payment method', [
              'Apple Pay · Preview only',
            ], selected: 0),
          ),
          featureRow(
            'Change plan',
            detail: 'Compare available plans',
            art: badge(Icons.workspace_premium_outlined),
            tap: () => open('plans'),
          ),
          featureRow(
            'Sidewave Plus',
            art: badge(Icons.headphones),
            tap: () => open('plus'),
          ),
          space(20),
          label('Receipts', size: 20),
          for (final month in ['December', 'November'])
            featureRow(
              '$month 24, 2026',
              detail: r'$9.99 · Paid',
              art: badge(Icons.receipt_long_outlined),
              tap: () => choose(context, '$month 24, 2026', [
                r'Individual · $9.99',
                'Apple Pay · Sample receipt',
              ]),
            ),
        ]);
      case 'confirmed':
        return FeaturePage(null, [
          space(68),
          SizedBox(
            height: 205,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                for (int i = 0; i < 47; i++)
                  Align(
                    alignment: Alignment(
                      (i * 83 % 353) / 177 - 1,
                      (i * 149 % 204) / 102 - 1,
                    ),
                    child: Transform.rotate(
                      angle: i * 1.3,
                      child: Container(
                        height: 14,
                        width: 6,
                        decoration: BoxDecoration(
                          color: catalog[i % 8].color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                const CircleAvatar(
                  radius: 42,
                  backgroundColor: panel,
                  child: Icon(
                    Icons.workspace_premium_outlined,
                    color: accent,
                    size: 39,
                  ),
                ),
              ],
            ),
          ),
          space(25),
          label('You’re all set', center: true, size: 25),
          space(18),
          caption(
            'Your ${plans[plan]} plan is active in this preview.',
            center: true,
          ),
          space(50),
          primary('Browse music', () => context.go('/search')),
        ], tint: const Color(0xff4e3860));
      case 'notifications':
        return FeaturePage('Notifications', [
          space(64),
          const Center(
            child: CircleAvatar(
              radius: 42,
              backgroundColor: panel,
              child: Icon(
                Icons.notifications_active_outlined,
                color: accent,
                size: 39,
              ),
            ),
          ),
          space(28),
          label('Never miss a new release', size: 24, center: true),
          space(22),
          caption(
            'Get a notification when an artist you follow shares new music. You can change this in Settings.',
            center: true,
          ),
          space(48),
          primary(
            data.alerts ? 'Turn off notifications' : 'Allow notifications',
            () {
              data.change(() => data.alerts = !data.alerts);
              notice(
                context,
                'Notification preference updated for this preview',
              );
            },
          ),
          space(16),
          primary('Maybe later', () => back(context), secondary: true),
        ]);
      case 'downloads':
        final items = [
          0,
          1,
          2,
          3,
        ].where((i) => selected == 0 || (selected == 1 ? i != 3 : i == 3));
        final count = data.progress.where((p) => p == 100).length;
        return FeaturePage(
          'Downloads',
          [
            pills(['All', 'Music', 'Podcasts'], selected, pick),
            space(32),
            caption('$count of 4 downloaded'),
            space(16),
            LinearProgressIndicator(
              value: count / 4,
              color: accent,
              backgroundColor: tonal,
              borderRadius: BorderRadius.circular(4),
              minHeight: 6,
            ),
            space(26),
            for (final i in items) _download(data, i, show),
          ],
          trailing: action(
            'Download settings',
            Icons.settings_outlined,
            () async {
              final n = await choose(
                context,
                'Download settings',
                ['Preview offline mode', 'Resume all downloads'],
                icons: [Icons.wifi_off, Icons.refresh],
              );
              if (!mounted) return;
              if (n == 0) open('offline');
              if (n == 1) {
                data.change(() {
                  data.paused.clear();
                  data.progress.fillRange(0, 4, 100);
                });
              }
            },
          ),
        );
      case 'offline':
        return FeaturePage('Downloads', [
          space(73),
          const Center(
            child: CircleAvatar(
              radius: 42,
              backgroundColor: panel,
              child: Icon(Icons.wifi_off, size: 39, color: accent),
            ),
          ),
          space(28),
          label('You’re offline', size: 25, center: true),
          space(20),
          caption(
            'Connect to Wi-Fi to continue your downloads. Saved files are still available.',
            center: true,
          ),
          space(46),
          primary('Try again', () {
            data.change(() => data.progress[3] = 32);
            back(context, '/downloads');
          }),
          space(14),
          primary(
            'View downloads',
            () => back(context, '/downloads'),
            secondary: true,
          ),
        ]);
      case 'activity':
        final bars = const [
          [65, 109, 72, 129, 106, 150, 80],
          [94, 125, 77, 52, 131, 106, 155],
          [60, 88, 112, 152, 120, 82, 109],
        ][selected];
        return FeaturePage(
          'Listening activity',
          [
            pills(['Week', 'Month', 'Year'], selected, pick),
            space(36),
            label(amount, size: 29),
            space(12),
            caption(
              const [
                'Up 18% from last week',
                'Up 10% from last month',
                'Up 23% from last year',
              ][selected],
            ),
            space(40),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, h) in bars.indexed)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 32,
                          height: h.toDouble(),
                          decoration: BoxDecoration(
                            color: h == bars.reduce((a, b) => a > b ? a : b)
                                ? accent
                                : tonal,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        space(14),
                        caption(
                          const [
                            ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
                            ['1', '5', '9', '13', '17', '21', '25'],
                            ['Jan', 'Mar', 'May', 'Jul', 'Sep', 'Nov', 'Dec'],
                          ][selected][i],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            space(29),
            label('Top artists', size: 20),
            space(10),
            for (final i in [0, 1])
              featureRow(
                catalog[i].artist,
                detail: i == 0 ? '3 hr 22 min' : '2 hr 18 min',
                art: ArtistMark(artist: artistCatalog[i], size: 48),
                tap: () => context.go('/home/artist/${artistCatalog[i].id}'),
              ),
            featureRow(
              'Weekly goal',
              detail: '3 of ${data.goal} episodes',
              art: badge(Icons.track_changes),
              tap: () => open('goal'),
            ),
          ],
          tint: const Color(0xff423256),
          trailing: action(
            'Share activity',
            Icons.ios_share,
            () => showContentShareSheet(
              context,
              heading: 'Share activity',
              title: amount,
              subtitle: 'Listening activity',
              artwork: sleeve(0, 140),
              accent: accent,
              details: amount,
              linkRoute: '/activity',
            ),
          ),
        );
      case 'goal':
        return FeaturePage(
          'Weekly goal',
          [
            space(52),
            Center(
              child: SizedBox.square(
                dimension: 216,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CircularProgressIndicator(
                        value: 3 / data.goal,
                        strokeWidth: 18,
                        backgroundColor: tonal,
                        color: accent,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        label('${(300 / data.goal).round()}%', size: 47),
                        caption('3 of ${data.goal} episodes'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            space(65),
            label(
              data.goal == 3
                  ? 'Goal reached'
                  : data.goal == 4
                  ? 'One more to go'
                  : '${data.goal - 3} more to go',
              size: 24,
            ),
            space(19),
            caption(
              data.goal == 3
                  ? 'You reached this week’s listening goal.'
                  : 'Finish ${data.goal - 3} more ${data.goal == 4 ? "episode" : "episodes"} by Sunday to reach this week’s goal.',
            ),
            space(37),
            featureRow(
              show.episodes[1].title,
              detail: 'Deep Cut · 16 min left',
              art: PodcastCover(show: show),
              end: const Icon(Icons.play_circle_outline),
              tap: () => context.go(
                '/home/podcast/deep-cut/episode/${show.episodes[1].id}',
              ),
            ),
          ],
          bottom: primary('Edit goal', () async {
            const goals = [3, 4, 5, 7, 10];
            final i = await choose(context, 'Weekly goal', [
              for (final n in goals) '$n episodes',
            ], selected: goals.indexOf(data.goal));
            if (i != null && mounted) {
              data.change(() => data.goal = goals[i]);
              ref.read(localStoreProvider).write('sidewave.goal.v1', goals[i]);
            }
          }, secondary: true),
        );
      default:
        final size = selected == 0
            ? 1
            : selected == 1
            ? 3
            : 6;
        return FeaturePage(
          'Home Screen widget',
          [
            space(29),
            label('Recently played', size: 27),
            space(14),
            caption('Jump back into your latest listens.'),
            space(64),
            Center(
              child: Container(
                width: selected == 0 ? 166 : 353,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(colors: [tonal, panel]),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.graphic_eq, color: accent),
                        const SizedBox(width: 6),
                        label('Sidewave'),
                      ],
                    ),
                    space(12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: selected == 0 ? 1 : 3,
                      crossAxisSpacing: 9,
                      mainAxisSpacing: 9,
                      children: [for (int i = 0; i < size; i++) sleeve(i, 150)],
                    ),
                  ],
                ),
              ),
            ),
            space(44),
            pills(['Small', 'Medium', 'Large'], selected, pick),
          ],
          bottom: primary(
            data.added && selected == data.widgetSize
                ? 'Widget added'
                : 'Add widget',
            () => data.change(() {
              data.widgetSize = selected;
              data.added = true;
            }),
          ),
        );
    }
  }

  Widget _download(ListeningDemo data, int i, PodcastShow show) {
    final done = data.progress[i] == 100, paused = data.paused.contains(i);
    return featureRow(
      i == 3 ? show.episodes.first.title : catalog[i].title,
      detail: done
          ? 'Downloaded'
          : paused
          ? 'Paused'
          : data.progress[i] == 0
          ? 'Waiting for Wi-Fi'
          : '${data.progress[i]}%',
      art: i == 3 ? PodcastCover(show: show) : sleeve(i),
      tap: () => context.go(
        i == 3
            ? '/home/podcast/deep-cut/episode/${show.episodes.first.id}'
            : '/home/release/${catalog[i].id}',
      ),
      end: action(
        done
            ? 'Remove download'
            : paused
            ? 'Resume download'
            : data.progress[i] == 0
            ? 'Retry download'
            : 'Pause download',
        done
            ? Icons.check_circle_outline
            : paused
            ? Icons.play_arrow
            : data.progress[i] == 0
            ? Icons.schedule
            : Icons.pause,
        () {
          if (data.progress[i] == 0) {
            open('offline');
            return;
          }
          data.change(() {
            if (done) {
              data.progress[i] = 1;
              data.paused.add(i);
            } else if (data.paused.remove(i)) {
              data.progress[i] = 100;
            } else {
              data.paused.add(i);
            }
          });
        },
      ),
    );
  }
}
