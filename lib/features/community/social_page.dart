import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../podcasts/podcast_catalog.dart';
import '../profile/local_profile.dart';
import 'message_media.dart';

const _modes = ['discover', 'following', 'followers', 'requests', 'blocked'];
const _names = ['Discover', 'Following', 'Followers', 'Requests', 'Blocked'];
const _activities = {
  'request': 'requested to follow you',
  'follow': 'followed you',
  'approved': 'approved your follow request',
  'message': 'sent you a message',
  'like': 'liked your comment',
  'reply': 'replied to your comment',
};
String _age(String? date) {
  final time = DateTime.tryParse(date ?? '');
  if (time == null) return '';
  final d = DateTime.now().difference(time);
  return d.inMinutes <= 0
      ? 'Now'
      : d.inMinutes < 60
      ? '${d.inMinutes}m'
      : d.inHours < 24
      ? '${d.inHours}h'
      : '${d.inDays}d';
}

Widget _face(Json person, [double radius = 23]) {
  final name = person['name'] as String;
  final initials = name
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .take(2)
      .map((s) => s.characters.first)
      .join()
      .toUpperCase();
  final color = const [
    accent,
    Color(0xfff0afcb),
    Color(0xfface1d5),
    Color(0xfff4d498),
    Color(0xffb8ceff),
  ][(person['handle'] as String).codeUnits.fold<int>(0, (x, y) => x + y) % 5];
  return CircleAvatar(
    radius: radius,
    backgroundColor: color,
    child: label(
      initials,
      size: radius * .65,
      color: ink,
      weight: FontWeight.w900,
    ),
  );
}

class SocialPage extends ConsumerStatefulWidget {
  const SocialPage(this.view, this.params, {super.key});
  final String view;
  final Map<String, String> params;
  @override
  ConsumerState<SocialPage> createState() => _SocialState();
}

class _SocialState extends ConsumerState<SocialPage> {
  String get view => widget.view;
  int? get who => int.tryParse(widget.params['who'] ?? '');
  String? get episode => widget.params['episode'];
  late int mode = _modes
      .indexOf(widget.params['mode'] ?? widget.params['tab'] ?? 'discover')
      .clamp(0, _modes.length - 1);
  final query = TextEditingController(), draft = TextEditingController();
  final scroll = ScrollController();
  final inputFocus = FocusNode();
  Timer? timer, debounce;
  late final account = ref.read(accountProvider);
  late final owner = account?.userId;
  Json? snapshot, reply, attachment;
  int filter = 0;
  bool waiting = false;
  bool get foreground =>
      mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool get liveView => const {'chat', 'inbox', 'notifications'}.contains(view);
  Future<void> watchChanges() async {
    final mark = snapshot?['cursor'];
    if (mark == null ||
        !liveView ||
        waiting ||
        me == null ||
        !foreground ||
        rows.length > 50 && view != 'chat') {
      return;
    }
    waiting = true;
    try {
      await account!.api.call('account/changes?after=$mark', owner: owner);
    } catch (_) {
      // Fall back to the existing refresh timer when offline.
      return;
    } finally {
      waiting = false;
    }
    if (!foreground || saving || loading) return;
    await load(quiet: true);
  }

  Json? get me => snapshot?['me'] as Json?;
  Json? get person => snapshot?['person'] as Json?;
  List<Json> rows = [];
  int serial = 0;
  bool loading = false, saving = false, more = false, unreadOnly = false;
  String? error, lastDraft, nonce;
  bool get byOffset => view == 'people' || view == 'inbox';

  @override
  void initState() {
    super.initState();
    if (owner == null) return;
    unawaited(load());
    if (view != 'settings') {
      timer = Timer.periodic(Duration(seconds: view == 'chat' ? 4 : 10), (_) {
        if (waiting ||
            loading ||
            saving ||
            me == null ||
            (rows.length > 50 && view != 'chat') ||
            ModalRoute.of(context)?.isCurrent != true ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        unawaited(load(quiet: true));
      });
    }
  }

  @override
  void dispose() {
    serial++;
    timer?.cancel();
    debounce?.cancel();
    query.dispose();
    draft.dispose();
    scroll.dispose();
    inputFocus.dispose();
    super.dispose();
  }

  Future<Json> request({Json? post, bool older = false}) {
    final args = {
      'view': view,
      if ((view == 'person' || view == 'chat') && who != null) 'who': '$who',
      if (view == 'comments' && episode != null) 'episode': episode!,
      if (view == 'people') ...{
        'mode': _modes[mode],
        if (mode != 4) 'q': query.text.trim(),
      },
      if (older && byOffset) 'offset': '${rows.length}',
      if (older && !byOffset && rows.isNotEmpty) 'before': '${rows.last['id']}',
    };
    final url = post == null
        ? Uri(path: 'account/social', queryParameters: args).toString()
        : 'account/social';
    return account!.api.call(url, owner: owner, data: post);
  }

  String failure(Object e) =>
      e is ApiFailure ? e.message : 'Check your connection and try again.';
  Future<void> load({bool quiet = false, bool older = false}) async {
    if (!mounted || owner == null) return;
    final token = ++serial;
    loading = true;
    try {
      final data = await request(older: older);
      if (!mounted || serial != token) return;
      final incoming = (data['rows'] as List).cast<Json>();
      final newMessage =
          view == 'chat' &&
          !older &&
          incoming.isNotEmpty &&
          (rows.isEmpty || incoming.first['id'] != rows.first['id']);
      final atBottom = !scroll.hasClients || scroll.position.extentAfter < 125;
      final height = scroll.hasClients ? scroll.position.maxScrollExtent : 0.0;
      setState(() {
        snapshot = data;
        error = null;
        // Keep paged chat history when the current page overlaps it. If
        // messages arrived faster than a page per poll, reload from the
        // newest contiguous page so there is no gap in the thread.
        final overlap =
            view == 'chat' &&
                !older &&
                incoming.isNotEmpty &&
                data['more'] == true
            ? rows.indexWhere((row) => row['id'] == incoming.last['id'])
            : -1;
        if (overlap >= 0) {
          rows = [...incoming, ...rows.skip(overlap + 1)];
        } else {
          more = data['more'] == true;
          if (older) {
            final loaded = rows.map((r) => r['id']).toSet();
            rows = [
              ...rows,
              ...incoming.where((r) => !loaded.contains(r['id'])),
            ];
          } else {
            rows = incoming;
          }
        }
      });
      if (view == 'chat' && (older || newMessage && (atBottom || !quiet))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !scroll.hasClients) return;
          final end = scroll.position.maxScrollExtent;
          scroll.jumpTo(
            older ? (scroll.offset + end - height).clamp(0.0, end) : end,
          );
        });
      }
      if (view == 'chat' &&
          incoming.isNotEmpty &&
          incoming.any((r) => r['recipient'] == owner && r['seen'] == false) &&
          ModalRoute.of(context)?.isCurrent == true) {
        await request(
          post: {'action': 'read', 'who': who, 'through': incoming.first['id']},
        );
      }
    } catch (e) {
      if (!mounted || token != serial) return;
      setState(() {
        error = failure(e);
        if (e is ApiFailure && [401, 403, 404].contains(e.status)) {
          snapshot = null;
          rows = [];
          reply = null;
        }
      });
    } finally {
      if (token == serial) {
        loading = false;
        if (mounted && error == null) unawaited(watchChanges());
      }
    }
  }

  Future<bool> write(Json body, {bool reload = true}) async {
    if (!mounted || saving) return false;
    serial++;
    loading = false;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await request(post: body);
      if (!mounted) return false;
      if (reload) await load();
      return mounted;
    } catch (e) {
      if (mounted) {
        if (e is ApiFailure && [401, 403, 404].contains(e.status)) await load();
        if (mounted) {
          setState(() => error = failure(e));
          notice(context, failure(e));
        }
      }
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> open(
    String destination, {
    int? id,
    String? tab,
    String? key,
  }) async {
    final uri = Uri(
      path: '/community/$destination',
      queryParameters: {
        if (id != null) 'who': '$id',
        'mode': ?tab,
        'episode': ?key,
      },
    );
    await context.push(uri.toString());
    if (mounted) await load();
  }

  Future<void> send() async {
    final pending = attachment;
    final typed = draft.text.trim();
    final text = typed.isEmpty && pending != null
        ? defaultBody(pending)
        : typed;
    if (text.isEmpty || saving) return;
    final chat = view == 'chat';
    final signature = '$view|$who|$episode|${reply?['id']}|$text|$pending';
    if (signature != lastDraft) {
      nonce = const Uuid().v4();
      lastDraft = signature;
    }
    if (await write({
          'action': chat ? 'message' : 'comment',
          'nonce': nonce,
          'body': text,
          if (chat) 'who': who,
          if (chat && pending != null) 'attachment': pending,
          if (!chat) 'episode': episode,
          if (reply != null) 'parent': reply!['parent'] ?? reply!['id'],
        }) &&
        mounted) {
      if (draft.text.trim() == typed) draft.clear();
      setState(() {
        reply = null;
        attachment = null;
        nonce = null;
        lastDraft = null;
      });
      if (!chat && scroll.hasClients) scroll.jumpTo(0);
    }
  }

  Future<void> report(String kind, int id) async {
    const reasons = ['Spam', 'Harassment', 'Hate speech', 'Other'];
    final value = await choose(context, 'Report $kind', reasons);
    if (value == null || !mounted) return;
    if (await write({
          'action': 'report',
          'ref': id,
          'kind': kind,
          'reason': reasons[value],
        }, reload: false) &&
        mounted) {
      notice(context, 'Report sent for review.');
    }
  }

  Future<void> block(Json p) async {
    final answer = await choose(context, 'Block @${p['handle']}?', [
      'Block listener',
      'Cancel',
    ]);
    if (answer != 0 || !mounted) return;
    if (await write({'action': 'block', 'who': p['id']}, reload: false) &&
        mounted) {
      back(context, '/home/messages');
    }
  }

  void changeMode(int i) {
    debounce?.cancel();
    query.clear();
    setState(() {
      mode = i;
      rows = [];
      more = false;
    });
    unawaited(load());
  }

  @override
  Widget build(BuildContext context) {
    if (owner == null) {
      return FeaturePage('Community', [
        caption('Sign in to connect with other listeners.'),
        space(18),
        primary('Sign in', () => context.push('/login')),
      ]);
    }
    if (snapshot == null) {
      return FeaturePage('Community', [
        if (error == null)
          const LinearProgressIndicator()
        else ...[
          caption(error!),
          space(18),
          primary('Try again', load),
        ],
      ]);
    }
    if (me == null || view == 'settings') {
      return _ProfileForm(
        key: ValueKey(me?['revision']),
        profile: me,
        initialName: ref.read(localProfileProvider).displayName,
        busy: saving,
        error: error,
        refresh: load,
        blocked: () => open('people', tab: 'blocked'),
        save: (value) async {
          final existing = me != null;
          if (await write(value) && context.mounted) {
            if (existing || view == 'settings') {
              back(context, '/home/messages');
            } else {
              notice(context, 'Your community profile is ready.');
            }
          }
        },
      );
    }
    final title = switch (view) {
      'inbox' => 'Messages',
      'chat' => person?['name'] as String? ?? 'Conversation',
      'person' => 'Profile',
      'people' => 'Listeners',
      'notifications' => 'Notifications',
      'comments' => 'Comments',
      'moderation' => 'Review reports',
      _ => 'Community',
    };
    final body = switch (view) {
      'inbox' => inbox(),
      'people' => people(),
      'person' => profile(),
      'chat' => conversation(),
      'comments' => comments(),
      'notifications' => alerts(),
      'moderation' => moderation(),
      _ => [caption('This page is unavailable.')],
    };
    return FeaturePage(
      title,
      [
        if (error != null) caption(error!),
        if (saving) const LinearProgressIndicator(minHeight: 2),
        ...body,
        if (more && view != 'chat')
          TextButton(
            onPressed: saving ? null : () => load(older: true),
            child: const Text('Show more'),
          ),
      ],
      fallback: '/home/messages',
      controller: scroll,
      tint: view == 'person' ? const Color(0xff422c56) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (view == 'people')
            action(
              'Friend activity',
              Icons.headphones_outlined,
              () => context.push('/friend-activity'),
            ),
          if (view == 'inbox')
            action(
              'Community profile',
              Icons.manage_accounts_outlined,
              () => open('settings'),
            ),
          if (view == 'chat')
            action(
              'View profile',
              Icons.person_outline_rounded,
              () => open('person', id: who),
            ),
          if (view == 'person' && who != owner)
            action('Profile options', Icons.more_horiz, () async {
              final choice = await choose(context, 'Profile options', [
                'Report profile',
                'Block listener',
              ]);
              if (!mounted || person == null) return;
              if (choice == 0) await report('profile', who!);
              if (choice == 1) await block(person!);
            }),
          IconButton(
            tooltip: 'Refresh',
            onPressed: saving ? null : load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      bottom:
          view == 'comments' || view == 'chat' && person?['canMessage'] == true
          ? composer()
          : null,
    );
  }

  List<Widget> inbox() {
    final inbox = rows.where((r) => !unreadOnly || r['unread'] > 0);
    final unread = snapshot!['unread'] as int;
    final requests = snapshot!['requests'] as int;
    return [
      InkWell(
        onTap: () => open('settings'),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xff513966), panel]),
          ),
          child: Row(
            children: [
              _face(me!, 25),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label(me!['name'], size: 19),
                    caption('@${me!['handle']}'),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: accent),
            ],
          ),
        ),
      ),
      space(12),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.person_search_outlined),
              label: const Text('Find listeners'),
              onPressed: () => open('people'),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filledTonal(
            style: IconButton.styleFrom(
              backgroundColor: tonal,
              foregroundColor: accent,
            ),
            tooltip: 'Notifications',
            onPressed: () => open('notifications'),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      if (requests > 0)
        featureRow(
          'Follow requests · $requests',
          art: badge(Icons.person_add_alt_1_outlined),
          tap: () => open('people', tab: 'requests'),
        ),
      if (me!['admin'] == true)
        featureRow(
          'Review reports',
          art: badge(Icons.flag_outlined),
          tap: () => open('moderation'),
        ),
      space(16),
      pills(
        ['All', 'Unread'],
        unreadOnly ? 1 : 0,
        (i) => setState(() => unreadOnly = i == 1),
      ),
      space(8),
      for (final row in inbox)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _face(row),
          title: label(row['name']),
          subtitle: Text(
            '${row['sender'] == owner ? 'You: ' : ''}${row['body']}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted),
          ),
          trailing: row['unread'] > 0
              ? Badge(label: Text('${row['unread']}'))
              : caption(_age(row['sentAt'])),
          onTap: () => open('chat', id: row['id']),
        ),
      if (inbox.isEmpty) ...[
        space(30),
        const Icon(Icons.forum_outlined, color: accent, size: 40),
        space(14),
        label(
          unreadOnly ? 'You’re all caught up.' : 'Start a conversation',
          center: true,
          size: 20,
        ),
        space(6),
        if (!unreadOnly)
          caption('Find someone you follow and send a message.', center: true),
      ],
    ];
  }

  List<Widget> people() => [
    if (mode == 0)
      featureRow(
        'Listener mixes',
        detail: 'Discover music and feature your picks',
        art: badge(Icons.queue_music_rounded),
        tap: () => context.push('/home/listeners/discover'),
      ),
    pills(_names, mode, changeMode),
    space(12),
    if (mode != 4)
      TextField(
        controller: query,
        maxLength: 60,
        autocorrect: false,
        decoration: const InputDecoration(
          counterText: '',
          hintText: 'Search by name or @handle',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (_) {
          debounce?.cancel();
          serial++;
          debounce = Timer(const Duration(milliseconds: 300), () => load());
        },
      ),
    space(12),
    if (rows.isEmpty)
      caption(
        mode == 3
            ? 'No pending requests.'
            : mode == 4
            ? 'No blocked listeners.'
            : 'No listeners found. Try an exact handle.',
        center: true,
      ),
    for (final p in rows)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _face(p),
        title: label(p['name']),
        subtitle: caption('@${p['handle']}'),
        onTap: mode == 4 ? null : () => open('person', id: p['id']),
        trailing: switch (mode) {
          3 => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              action(
                'Approve',
                Icons.check,
                () => write({'action': 'approve', 'who': p['id']}),
              ),
              action(
                'Decline',
                Icons.close,
                () => write({'action': 'decline', 'who': p['id']}),
              ),
            ],
          ),
          4 => TextButton(
            onPressed: () => write({'action': 'unblock', 'who': p['id']}),
            child: const Text('Unblock'),
          ),
          2 => action(
            'Remove follower',
            Icons.person_remove_outlined,
            () async {
              final answer = await choose(context, 'Remove @${p['handle']}?', [
                'Remove follower',
                'Cancel',
              ]);
              if (answer == 0) {
                await write({'action': 'remove', 'who': p['id']});
              }
            },
          ),
          _ => Icon(
            p['private'] == true
                ? Icons.lock_outline_rounded
                : Icons.chevron_right_rounded,
            color: muted,
          ),
        },
      ),
  ];
  List<Widget> profile() {
    final p = person!;
    final mine = p['id'] == owner;
    final follow = p['relation'] == 'none';
    return [
      space(26),
      Center(child: _face(p, 48)),
      space(14),
      label(p['name'], size: 26, center: true),
      space(5),
      caption('@${p['handle']}', center: true),
      space(18),
      if (p['bio'] == null)
        caption('This profile is private. Follow to see more.', center: true)
      else ...[
        if (p['bio'] != '')
          label(p['bio'], center: true, weight: FontWeight.w500),
        space(12),
        caption(
          '${p['followers']} followers  ·  ${p['following']} following',
          center: true,
        ),
      ],
      if (p['hasMix'] == true || mine) ...[
        space(14),
        featureRow(
          p['hasMix'] == true ? 'Featured mix' : 'Feature a mix',
          art: badge(Icons.queue_music_outlined),
          tap: () async {
            await context.push(
              p['hasMix'] == true
                  ? '/home/listeners/mix?who=${p["id"]}'
                  : '/home/listeners/edit',
            );
            if (mounted) await load();
          },
        ),
      ],
      space(26),
      if (mine)
        primary('Edit community profile', () => open('settings'))
      else ...[
        primary(
          follow
              ? (p['private'] == true ? 'Request to follow' : 'Follow')
              : p['relation'] == 'pending'
              ? 'Cancel request'
              : 'Unfollow',
          saving
              ? null
              : () => write({
                  'action': follow ? 'follow' : 'unfollow',
                  'who': who,
                }),
          secondary: !follow,
        ),
        space(10),
        if (p['canMessage'] == true)
          primary('Message', () => open('chat', id: who), secondary: true)
        else
          caption(
            'Messaging depends on both listeners’ privacy settings.',
            center: true,
          ),
      ],
    ];
  }

  Widget composer() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (reply != null)
        Row(
          key: const ValueKey('reply-banner'),
          children: [
            Expanded(
              child: Text(
                'Replying to @${reply!['handle']}',
                style: const TextStyle(color: accent),
              ),
            ),
            action(
              'Cancel reply',
              Icons.close,
              () => setState(() => reply = null),
            ),
          ],
        ),
      if (attachment case final Json shared) ...[
        AttachmentCard(
          shared,
          remove: () {
            if (!saving) setState(() => attachment = null);
          },
        ),
        space(8),
      ],
      Row(
        key: const ValueKey('message-field'),
        children: [
          if (view == 'chat')
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: accent),
              tooltip: 'Share music',
              onPressed: saving
                  ? null
                  : () async {
                      final data = await pickMedia(
                        context,
                        ref,
                        snapshot?['hostRoom'],
                      );
                      if (mounted && data != null) {
                        setState(() => attachment = data);
                      }
                    },
            ),
          Expanded(
            child: TextField(
              controller: draft,
              focusNode: inputFocus,
              enabled: !saving,
              maxLength: view == 'chat' ? 1500 : 1000,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                counterText: '',
                hintText: view == 'chat'
                    ? 'Message'
                    : reply != null
                    ? 'Write a reply'
                    : 'Add a public comment',
              ),
            ),
          ),
          IconButton(
            tooltip: 'Send',
            color: accent,
            onPressed: saving ? null : send,
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    ],
  );
  List<Widget> conversation() => [
    if (more)
      TextButton(
        onPressed: () => load(older: true),
        child: const Text('Earlier messages'),
      ),
    if (rows.isEmpty) ...[
      space(44),
      Center(child: _face(person!, 36)),
      space(12),
      caption('Conversation with @${person!['handle']}', center: true),
      space(24),
    ],
    for (final r in rows.reversed)
      Align(
        alignment: r['sender'] == owner
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          constraints: const BoxConstraints(maxWidth: 285),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          decoration: BoxDecoration(
            color: r['sender'] == owner ? accent : panel,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (r['attachment'] case final Json data) ...[
                AttachmentCard(
                  data,
                  message: r['id'],
                  mine: r['sender'] == owner,
                ),
                space(6),
              ],
              if (r['attachment'] == null ||
                  r['body'] != defaultBody(r['attachment']))
                label(
                  r['body'],
                  color: r['sender'] == owner ? ink : null,
                  weight: FontWeight.w500,
                ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  label(
                    _age(r['sentAt']),
                    size: 12,
                    color: r['sender'] == owner ? ink : muted,
                  ),
                  if (r['sender'] == owner)
                    label(
                      r['seen'] == true ? 'Seen' : 'Sent',
                      size: 12,
                      color: ink,
                    ),
                  if (r['sender'] != owner)
                    TextButton(
                      onPressed: () => report('message', r['id']),
                      child: const Text('Report'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    if (person?['canMessage'] != true)
      caption('Messaging is off for this conversation.', center: true),
  ];
  List<Widget> comments() {
    final title = podcastCatalog
        .expand((s) => s.episodes.where((e) => '${s.id}/${e.id}' == episode))
        .firstOrNull
        ?.title;
    return [
      label(title ?? 'Episode discussion', size: 21),
      space(8),
      caption('Other community members can see your comments and handle.'),
      space(18),
      if (rows.isEmpty) caption('Start the discussion.', center: true),
      for (final c in rows) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _face(c, 19),
          title: label(c['name']),
          subtitle: caption('@${c['handle']} · ${_age(c['sentAt'])}'),
          onTap: () => open('person', id: c['author']),
          trailing: c['author'] == owner
              ? action('Delete comment', Icons.delete_outline, () async {
                  if (await choose(context, 'Delete this comment?', [
                        'Delete',
                        'Cancel',
                      ]) ==
                      0) {
                    await write({'action': 'delete', 'ref': c['id']});
                  }
                })
              : action(
                  'Report comment',
                  Icons.flag_outlined,
                  () => report('comment', c['id']),
                ),
        ),
        if (c['parent'] != null)
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: const BoxDecoration(
              color: panel,
              border: Border(left: BorderSide(color: accent, width: 3)),
            ),
            child: caption(c['quote'] ?? 'Comment removed'),
          ),
        label(c['body'], weight: FontWeight.w400),
        Row(
          children: [
            TextButton.icon(
              onPressed: () => write({
                'action': 'like',
                'value': c['liked'] != true,
                'ref': c['id'],
              }),
              icon: Icon(
                c['liked'] == true ? Icons.favorite : Icons.favorite_border,
                size: 18,
              ),
              label: Text('${c['likes']}'),
            ),
            TextButton(
              onPressed: () {
                setState(() => reply = c);
                inputFocus.requestFocus();
              },
              child: const Text('Reply'),
            ),
          ],
        ),
        const Divider(),
      ],
    ];
  }

  bool showAlert(Json row) => switch (filter) {
    1 => row['seen'] != true,
    2 => row['kind'] == 'message',
    3 => row['media'] == 'party',
    _ => true,
  };
  String activityTitle(Json row) => switch (row['media']) {
    'song' => 'shared a song',
    'playlist' => 'shared a playlist',
    'party' => 'invited you to listen together',
    _ => _activities[row['kind']] ?? 'sent an update',
  };

  List<Widget> alerts() => [
    pills(
      ['All', 'Unread', 'Messages', 'Invites'],
      filter,
      (n) => setState(() => filter = n),
    ),
    space(12),
    featureRow(
      'Notification settings',
      detail: 'Messages, invites and push alerts',
      art: badge(Icons.tune_rounded),
      tap: () async {
        await context.push('/notification-settings');
        if (mounted) await load();
      },
    ),
    featureRow(
      'Download alerts',
      detail: 'Manage this device',
      art: badge(Icons.notifications_outlined),
      tap: () => context.push('/devices'),
    ),
    if (snapshot!['requests'] > 0)
      featureRow(
        'Follow requests · ${snapshot!['requests']}',
        tap: () => open('people', tab: 'requests'),
      ),
    if (!rows.any(showAlert)) ...[
      space(44),
      caption('You’re all caught up.', center: true),
    ],
    if (rows.isNotEmpty && snapshot!['unread'] > 0)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () =>
              write({'action': 'seen', 'through': rows.first['id']}),
          child: const Text('Mark all read'),
        ),
      ),
    for (final a in rows.where(showAlert))
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _face(a),
        title: label(
          '${a['name']} ${activityTitle(a)}',
          weight: a['seen'] == true ? FontWeight.w400 : FontWeight.w700,
        ),
        trailing: a['seen'] == true
            ? caption(_age(a['sentAt']))
            : const Icon(Icons.circle, size: 9, color: accent),
        onTap: () async {
          if (a['seen'] != true) {
            await write({'action': 'dismiss', 'id': a['id']}, reload: false);
            if (!mounted) return;
          }
          if (a['episode'] != null) {
            open('comments', key: a['episode']);
          } else if (a['kind'] == 'request') {
            open('people', tab: 'requests');
          } else {
            open(a['kind'] == 'message' ? 'chat' : 'person', id: a['author']);
          }
        },
      ),
    space(20),
    primary('Community profile', () => open('settings'), secondary: true),
  ];
  List<Widget> moderation() => [
    if (rows.isEmpty) caption('No open reports.'),
    for (final r in rows)
      featureRow(
        '${r['reason']} · ${r['kind']}',
        detail: '@${r['handle']}\n${r['evidence']}',
        tap: () async {
          final index = await choose(context, 'Review report', [
            'Mark reviewed',
            'Dismiss',
            if (r['kind'] == 'comment') 'Remove comment',
          ]);
          if (index != null) {
            await write({
              'action': 'review',
              'ref': r['id'],
              'status': ['reviewed', 'dismissed', 'removed'][index],
            });
          }
        },
      ),
  ];
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({
    super.key,
    required this.profile,
    required this.initialName,
    required this.busy,
    required this.error,
    required this.refresh,
    required this.blocked,
    required this.save,
  });
  final Json? profile;
  final String initialName;
  final String? error;
  final bool busy;
  final VoidCallback refresh, blocked;
  final ValueChanged<Json> save;
  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  late final name = TextEditingController(
    text: widget.profile?['name'] ?? widget.initialName,
  );
  late final handle = TextEditingController(
    text: widget.profile?['handle'] ?? '',
  );
  late final bio = TextEditingController(text: widget.profile?['bio'] ?? '');
  late bool hidden = widget.profile?['private'] ?? true,
      listed = widget.profile?['listed'] ?? false,
      alerts = widget.profile?['alerts'] ?? true;
  late String messages = widget.profile?['messages'] ?? 'mutual';
  static const policies = {
    'mutual': 'Mutual followers',
    'everyone': 'Everyone',
    'none': 'No one',
  };
  String? invalid;
  @override
  void dispose() {
    name.dispose();
    handle.dispose();
    bio.dispose();
    super.dispose();
  }

  void save() {
    final id = handle.text.trim().toLowerCase();
    if (name.text.trim().isEmpty ||
        !RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(id)) {
      setState(
        () => invalid = 'Use a name and a handle with 3–24 letters, numbers or underscores.',
      );
      return;
    }
    setState(() => invalid = null);
    widget.save({
      'action': 'profile',
      'name': name.text.trim(),
      'handle': id,
      'bio': bio.text.trim(),
      'listed': listed,
      'private': hidden,
      'alerts': alerts,
      'messages': messages,
      'revision': widget.profile?['revision'] ?? 0,
    });
  }

  @override
  Widget build(BuildContext context) {
    final fresh = widget.profile == null;
    return FeaturePage(
      'Community profile',
      [
        if (fresh) ...[
          label('Choose how listeners see you', size: 23),
          space(10),
          caption(
            'Your name and handle appear on your profile and comments. Your email stays private.',
          ),
          space(20),
        ],
        if (widget.error != null) caption(widget.error!),
        TextField(
          controller: name,
          maxLength: 32,
          decoration: const InputDecoration(labelText: 'Community name'),
        ),
        TextField(
          controller: handle,
          maxLength: 24,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Handle',
            prefixText: '@',
            hintText: 'your_handle',
          ),
        ),
        TextField(
          controller: bio,
          maxLength: 160,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Bio'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: hidden,
          onChanged: (v) => setState(() => hidden = v),
          title: label('Private profile'),
          subtitle: caption(
            'Approve new followers before they see your bio and counts.',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: listed,
          onChanged: (v) => setState(() => listed = v),
          title: label('Show in discovery'),
          subtitle: caption(
            'When off, listeners can still find your exact handle.',
          ),
        ),
        featureRow(
          'Direct messages',
          detail: policies[messages],
          tap: () async {
            final result = await choose(
              context,
              'Who can message you?',
              policies.values.toList(),
              selected: policies.keys.toList().indexOf(messages),
            );
            if (result != null && mounted) {
              setState(() => messages = policies.keys.elementAt(result));
            }
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: alerts,
          onChanged: (v) => setState(() => alerts = v),
          title: label('In-app notifications'),
          subtitle: caption('New follows, messages, likes and replies'),
        ),
        if (!fresh) featureRow('Blocked listeners', tap: widget.blocked),
      ],
      trailing: fresh
          ? null
          : action('Reload profile', Icons.refresh, widget.refresh),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (invalid != null) caption(invalid!),
          primary(
            widget.busy
                ? 'Saving…'
                : fresh
                ? 'Create community profile'
                : 'Save changes',
            widget.busy ? null : save,
          ),
        ],
      ),
    );
  }
}
