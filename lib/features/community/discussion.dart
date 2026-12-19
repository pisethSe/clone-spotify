import 'package:uuid/uuid.dart';

import '../account/account.dart';
import '../account/api.dart';
import '../../core/storage/local_store.dart';
import '../catalog/catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';
import 'social_page.dart';
import 'people.dart';

class _Comment {
  _Comment(this.person, this.body, this.score);
  final int person, score;
  final String body;
  bool liked = false;
  int get votes => score + (liked ? 1 : 0);
}

final _threads = Provider((_) => <String, List<_Comment>>{});
final _ratings = Provider((ref) {
  final value = ref.read(localStoreProvider).read('sidewave.ratings.v1');
  return value is Map ? Map<String, int>.from(value) : <String, int>{};
});

class DiscussionPage extends ConsumerStatefulWidget {
  const DiscussionPage(this.view, this.params, {super.key});
  final String view;
  final Map<String, String> params;
  @override
  ConsumerState<DiscussionPage> createState() => _DiscussionPageState();
}

class _DiscussionPageState extends ConsumerState<DiscussionPage> {
  int order = 0, category = 2;
  late final show = podcastCatalog.firstWhere(
    (s) => s.id == (widget.params['show'] ?? 'deep-cut'),
    orElse: () => podcastCatalog.first,
  );
  late final episode = show.episodes.firstWhere(
    (e) => e.id == widget.params['episode'],
    orElse: () => show.episodes.first,
  );
  late int stars = ref.read(_ratings)[show.id] ?? 0;
  String? reply;
  bool sending = false;
  String? lastDraft, requestId;
  static const categories = ['Search', 'Library', 'Player', 'Other'];
  Future<void> send() async {
    final account = ref.read(accountProvider);
    if (account == null || !account.signedIn) {
      context.push('/login');
      return;
    }
    final text = note.text.trim();
    if (text.isEmpty) {
      focus.requestFocus();
      notice(context, 'Enter your feedback first.');
      return;
    }
    if (sending) return;
    final draft = '$category|$text';
    if (lastDraft != draft) {
      requestId = const Uuid().v4();
      lastDraft = draft;
    }
    setState(() => sending = true);
    try {
      await account.submit(requestId!, categories[category], text);
      if (mounted) context.pushReplacement('/feedback-received');
    } catch (e) {
      if (mounted) {
        setState(() => sending = false);
        notice(
          context,
          e is ApiFailure
              ? e.message
              : 'Couldn’t send feedback. Please try again.',
        );
      }
    }
  }

  final note = TextEditingController();
  final focus = FocusNode();
  @override
  void dispose() {
    note.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    final signed = account?.signedIn == true;
    if (signed && widget.view == 'comments') {
      return SocialPage('comments', {'episode': '${show.id}/${episode.id}'});
    }

    if (widget.view == 'feedback' ||
        (widget.view == 'feedback-received' && account?.receipt == null)) {
      if (!signed) {
        return FeaturePage('Send feedback', [
          space(34),
          label('What could we improve?', size: 23),
          space(22),
          caption('Sign in to share feedback with the Sidewave team.'),
        ], bottom: primary('Sign in to send feedback', send));
      }
      return FeaturePage(
        'Send feedback',
        [
          space(34),
          label('What could we improve?', size: 23),
          space(22),
          pills(categories, category, (i) {
            if (!sending) setState(() => category = i);
          }),
          space(22),
          TextField(
            controller: note,
            enabled: !sending,
            focusNode: focus,
            maxLines: 7,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText: 'Tell us what would help…',
            ),
          ),
          space(10),
          caption('Please leave out private details.'),
        ],
        bottom: primary(
          sending ? 'Sending…' : 'Send feedback',
          sending ? null : send,
        ),
      );
    }
    if (widget.view == 'feedback-received') {
      return FeaturePage(null, [
        space(MediaQuery.sizeOf(context).height * .24),
        const CircleAvatar(
          radius: 43,
          backgroundColor: panel,
          child: Icon(Icons.check_circle_outline, size: 39, color: accent),
        ),
        space(25),
        label('Thanks for sharing', size: 25, center: true),
        space(22),
        caption(
          'Receipt ${account!.receipt!.substring(0, 8).toUpperCase()} · Feedback received',
          center: true,
        ),
        space(44),
        primary('Done', () => back(context, '/settings')),
      ], tint: const Color(0xff39314d));
    }
    if (widget.view == 'rating') {
      return FeaturePage(
        'Rate this show',
        [
          space(34),
          Center(
            child: SizedBox.square(
              dimension: 170,
              child: PodcastCover(show: show),
            ),
          ),
          space(26),
          label(show.name, size: 26, center: true),
          space(18),
          caption('How are you enjoying this show?', center: true),
          space(32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 1; i <= 5; i++)
                Flexible(
                  child: IconButton(
                    tooltip: '$i stars',
                    onPressed: () => setState(() => stars = i),
                    icon: Icon(
                      i <= stars ? Icons.star : Icons.star_border,
                      size: 37,
                      color: i <= stars ? const Color(0xfff2de92) : muted,
                    ),
                  ),
                ),
            ],
          ),
          space(17),
          label(
            stars == 0 ? 'Tap a star' : '$stars out of 5',
            center: true,
            color: const Color(0xfff2de92),
          ),
        ],
        bottom: primary(
          'Submit rating',
          stars == 0
              ? null
              : () {
                  ref.read(_ratings)[show.id] = stars;
                  ref
                      .read(localStoreProvider)
                      .write(
                        'sidewave.ratings.v1',
                        Map<String, int>.of(ref.read(_ratings)),
                      );
                  notice(
                    context,
                    signed
                        ? 'Rating added to your library'
                        : 'Rating saved on this device',
                  );
                  back(context, '/home/podcast/${show.id}');
                },
        ),
      );
    }
    final thread = ref
        .read(_threads)
        .putIfAbsent(
          '${show.id}/${episode.id}',
          () => [
            _Comment(3, 'How do they pick which take to keep?', 4),
            _Comment(
              2,
              'I could hear the change even on my phone. Loved this.',
              12,
            ),
            _Comment(1, 'That second take gave me chills.', 18),
          ].reversed.toList(),
        );
    final comments = [...thread];
    if (order == 0) comments.sort((a, b) => b.votes.compareTo(a.votes));
    void add(String value) => setState(() {
      thread.insert(
        0,
        _Comment(0, reply == null ? value : '@$reply $value', 0),
      );
      reply = null;
      order = 1;
    });
    return FeaturePage(
      'Comments',
      [
        featureRow(
          episode.title,
          detail: show.name,
          art: PodcastCover(show: show),
        ),
        space(12),
        pills(['Top', 'Newest'], order, (i) => setState(() => order = i)),
        space(22),
        if (comments.isEmpty) caption('Start the conversation.'),
        for (final c in comments)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => context.push('/library/person?who=${c.person}'),
                  child: face(c.person, 38),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: label(
                              c.person == 0 ? 'You' : names[c.person],
                              size: 15,
                            ),
                          ),
                          action(
                            'Options for ${names[c.person]}',
                            Icons.more_horiz,
                            () async {
                              if (c.person == 0) {
                                if (await choose(context, 'Your comment', [
                                          'Delete comment',
                                        ]) ==
                                        0 &&
                                    mounted) {
                                  setState(() => thread.remove(c));
                                }
                                return;
                              }
                              final result = await choose(
                                context,
                                'Report comment',
                                [
                                  'Spam',
                                  'Harmful content',
                                  'Harassment',
                                  'Something else',
                                ],
                                icons: [
                                  Icons.flag_outlined,
                                  Icons.error_outline,
                                  Icons.person_outline,
                                  Icons.more_horiz,
                                ],
                              );
                              if (result != null && context.mounted) {
                                setState(() => thread.remove(c));
                                notice(
                                  context,
                                  'Comment hidden in this preview',
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      label(c.body, size: 15, weight: FontWeight.w400),
                      space(8),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => setState(() => c.liked = !c.liked),
                            icon: Icon(
                              c.liked
                                  ? Icons.thumb_up
                                  : Icons.thumb_up_outlined,
                              size: 18,
                            ),
                            label: Text('${c.votes}'),
                            style: TextButton.styleFrom(
                              foregroundColor: c.liked ? accent : muted,
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(
                              () => reply = names[c.person].split(' ').first,
                            ),
                            child: const Text('Reply'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      trailing: action(
        'Sort comments',
        Icons.filter_list,
        () => setState(() => order = 1 - order),
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (reply != null)
            Row(
              children: [
                Expanded(child: caption('Replying to $reply')),
                action(
                  'Cancel reply',
                  Icons.close,
                  () => setState(() => reply = null),
                ),
              ],
            ),
          Composer(
            'Add a comment',
            add,
            attach: () async {
              final i = await choose(
                context,
                'Share a track',
                catalog.map((s) => s.title).toList(),
              );
              if (i != null && mounted) add('♫  ${catalog[i].title}');
            },
          ),
        ],
      ),
    );
  }
}
