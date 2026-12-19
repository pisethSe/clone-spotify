import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import '../../core/widgets/record_art.dart';

class FriendActivityPage extends ConsumerStatefulWidget {
  const FriendActivityPage({super.key});
  @override
  ConsumerState<FriendActivityPage> createState() => _FriendActivityState();
}

class _FriendActivityState extends ConsumerState<FriendActivityPage>
    with WidgetsBindingObserver {
  Json? result;
  String? error;
  bool saving = false, loading = false, active = true;
  Timer? poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
    poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (active && ModalRoute.of(context)?.isCurrent == true) refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    if (active) refresh();
  }

  @override
  void dispose() {
    poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> refresh([bool? share]) async {
    final account = ref.read(accountProvider);
    final user = account?.userId;
    if (account == null || user == null || loading) return;
    loading = true;
    if (share != null) setState(() => saving = true);
    try {
      final data = await account.api
          .call(
            'account/friend-activity',
            owner: user,
            data: share == null
                ? {'action': 'get'}
                : {'action': 'set', 'enabled': share},
          )
          .timeout(const Duration(seconds: 7));
      if (mounted && account.userId == user) {
        result = data;
        error = null;
      }
    } catch (e) {
      result = null;
      error = e is ApiFailure
          ? e.message
          : 'Couldn’t update friend activity. Check your connection.';
    } finally {
      loading = false;
      if (mounted) setState(() => saving = false);
    }
  }

  String age(String playedAt) {
    final gap = DateTime.now().difference(DateTime.parse(playedAt));
    return gap.inMinutes < 1
        ? 'Just now'
        : gap.inHours < 1
        ? '${gap.inMinutes}m ago'
        : '${gap.inHours}h ago';
  }

  Widget song(Json event) {
    final track = ref
        .read(musicProvider)
        .tracks
        .where((t) => t.id == event['track'])
        .firstOrNull;
    return featureRow(
      event['name'],
      detail: '${event['title']} · ${age(event['playedAt'])}',
      art: track == null
          ? badge(Icons.music_note)
          : RecordArt(track: track.id, color: track.color, radius: 6),
      tap: () => context.push('/home/release/${event['track']}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signed = ref.watch(accountProvider)?.signedIn == true;
    final songs = (result?['activity'] as List? ?? []).cast<Json>();
    final library = {for (final t in ref.watch(musicProvider).tracks) t.id: t};
    final queue = <Release>[
      for (final id in songs.map((s) => s['track']).toSet()) ?library[id],
    ];
    final selected =
        ref.watch(previewQueueOrderProvider).source == 'mix:friends';
    final player = ref.watch(previewPlayerProvider);
    final playing = selected && player?.status == PreviewStatus.playing;
    return FeaturePage(
      'Friend activity',
      [
        if (!signed) ...[
          caption('Sign in to see what friends are listening to.'),
          space(18),
          primary('Sign in', () => context.push('/login')),
        ] else if (error != null) ...[
          caption(error!),
          space(16),
          primary('Try again', refresh),
        ] else if (result == null)
          const LinearProgressIndicator()
        else ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.graphic_eq_rounded, color: accent, size: 30),
                space(12),
                label('Listen together', size: 24),
                space(6),
                caption('Start a shared queue or join a friend with a code.'),
                space(16),
                primary('Open session', () => context.push('/session')),
              ],
            ),
          ),
          space(22),
          if (result!['profile'] != true) ...[
            label('Find your friends', size: 22),
            space(8),
            caption(
              'Create a community profile and follow each other to see recent songs.',
            ),
            space(12),
            primary(
              'Set up profile',
              () => community('settings'),
              secondary: true,
            ),
          ] else ...[
            space(8),
            Row(
              children: [
                Expanded(child: label('Share listening activity')),
                Switch(
                  value: result!['enabled'] == true,
                  onChanged: saving ? null : refresh,
                ),
              ],
            ),
            caption(
              'Only mutual followers can see your latest song from the past 24 hours. Sharing starts when you turn this on. Turn it off to remove your song from their feeds.',
            ),
            space(18),
            label('Last 24 hours', size: 22),
            space(4),
            if (songs.isEmpty) ...[
              space(10),
              caption(
                'No songs to show yet. Friends who follow you back can choose to share their latest play.',
              ),
            ] else ...[
              if (queue.isNotEmpty) ...[
                space(14),
                primary(
                  playing ? 'Pause friends’ picks' : 'Play friends’ picks',
                  () {
                    final current = selected
                        ? queue
                              .where((t) => t.id == player?.release.id)
                              .firstOrNull
                        : null;
                    ref
                        .read(previewPlayerProvider.notifier)
                        .playFrom(
                          current ?? queue.first,
                          queue,
                          source: 'mix:friends',
                          title: 'Friends’ picks',
                        );
                  },
                  secondary: true,
                ),
              ],
              for (final event in songs) song(event),
            ],
            featureRow(
              'Listener mixes',
              art: badge(Icons.queue_music),
              tap: () async {
                await context.push('/home/listeners/discover');
                if (mounted) await refresh();
              },
            ),
            TextButton.icon(
              onPressed: () => community('people'),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Find friends'),
            ),
          ],
        ],
      ],
      tint: const Color(0xff382957),
      trailing: signed
          ? action('Refresh activity', Icons.refresh, refresh)
          : null,
    );
  }

  Future<void> community(String route) async {
    await context.push('/community/$route');
    if (mounted) await refresh();
  }
}
