import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import 'social_page.dart';
import '../account/account.dart';
import '../catalog/catalog.dart';
import '../player/preview_player.dart';

const names = [
  'Alex Kim',
  'Rae Morgan',
  'Jules Song',
  'Ivan Bell',
  'Lou Santos',
  'Echo Lin',
];
const previews = [
  'New message',
  'Shared a playlist',
  'See you at Echo Hall!',
  'Sent a track',
  'Love this episode.',
  'Are you going on Friday?',
];
const lists = ['Closing time', 'Morning in June', 'Friday nights'];
const covers = [3, 5, 2];
const avatarColors = [0, 1, 2, 3, 4, 5];

Widget face(int i, [double size = 48]) => CircleAvatar(
  radius: size / 2,
  backgroundColor: catalog[avatarColors[i]].color,
  child: label(
    names[i].split(' ').map((s) => s[0]).join(),
    size: size * .3,
    color: ink,
    weight: FontWeight.w900,
  ),
);

class People extends ChangeNotifier {
  final follows = {0, 3};
  final unread = {1, 2};
  final messages = <int, List<String>>{};
  final invites = <String>{};
  final order = [1, 2, 3, 4, 5];
  void toggle<T>(Set<T> set, T id) {
    if (!set.add(id)) set.remove(id);
    notifyListeners();
  }

  void read(int i) {
    if (unread.remove(i)) notifyListeners();
  }

  void send(int i, String value) {
    (messages[i] ??= []).add(value);
    order
      ..remove(i)
      ..insert(0, i);
    notifyListeners();
  }
}

final peopleProvider = Provider((ref) {
  final p = People();
  ref.onDispose(p.dispose);
  return p;
});

class PeoplePage extends ConsumerStatefulWidget {
  const PeoplePage(this.view, this.params, {super.key});
  final String view;
  final Map<String, String> params;
  @override
  ConsumerState<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends ConsumerState<PeoplePage> {
  late int filter = widget.params['tab'] == 'following' ? 1 : 0;
  @override
  void didUpdateWidget(covariant PeoplePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view == 'listeners' &&
        widget.params['tab'] != oldWidget.params['tab']) {
      filter = widget.params['tab'] == 'following' ? 1 : 0;
    }
  }

  String query = '';
  final scroll = ScrollController();
  int get who => (int.tryParse(widget.params['who'] ?? '') ?? 1).clamp(0, 5);
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void profile(int i) => context.push('/library/person?who=$i');
  void chat(int i) {
    ref.read(peopleProvider).read(i);
    context.push('/chat?who=$i');
  }

  void send(String text) {
    ref.read(peopleProvider).send(who, text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget person(int i, String subtitle, Widget end, {VoidCallback? open}) =>
      featureRow(
        names[i],
        detail: subtitle,
        art: face(i),
        end: end,
        tap: open ?? () => profile(i),
      );
  Widget small(String name, bool active, VoidCallback tap) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(82, 38),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      shape: const StadiumBorder(),
      backgroundColor: active ? panel : accent,
      foregroundColor: active ? Colors.white : ink,
    ),
    onPressed: tap,
    child: Text(name),
  );
  Widget bubble(String value, bool mine) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 265),
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 17),
      decoration: BoxDecoration(
        color: mine ? accent : panel,
        borderRadius: BorderRadius.circular(19),
      ),
      child: label(value, color: mine ? ink : null, weight: FontWeight.w500),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (ref.watch(accountProvider)?.signedIn == true &&
        const [
          'messages',
          'chat',
          'listeners',
          'person',
        ].contains(widget.view)) {
      final view = switch (widget.view) {
        'messages' => 'inbox',
        'listeners' => 'people',
        _ => widget.view,
      };
      return SocialPage(view, widget.params);
    }
    final data = ref.watch(peopleProvider);
    return ListenableBuilder(listenable: data, builder: (_, _) => body(data));
  }

  Widget body(People data) {
    final i = who;
    final followed = data.follows.contains(i);
    switch (widget.view) {
      case 'messages':
        final items = data.order
            .where(
              (k) =>
                  filter == 0 ||
                  (filter == 1 ? data.unread.contains(k) : k == 5),
            )
            .toList();
        return FeaturePage(
          'Messages',
          [
            pills(
              ['All', 'Unread', 'Requests'],
              filter,
              (n) => setState(() => filter = n),
            ),
            space(18),
            if (items.isEmpty) caption('You’re all caught up.', center: true),
            for (final k in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: face(k),
                  title: label(names[k]),
                  subtitle: Text(
                    data.messages[k]?.last ?? previews[k],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted),
                  ),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      caption(
                        data.messages[k] != null
                            ? 'Now'
                            : const ['', '1m', '13m', '2h', 'Fri', 'Thu'][k],
                      ),
                      space(6),
                      if (data.unread.contains(k))
                        const CircleAvatar(radius: 4, backgroundColor: accent),
                    ],
                  ),
                  onTap: () => chat(k),
                ),
              ),
          ],
          trailing: action('New message', Icons.edit_outlined, () async {
            final n = await choose(context, 'New message', names);
            if (n != null && mounted) chat(n);
          }),
        );
      case 'chat':
        final playing = ref.watch(previewPlayerProvider);
        final current =
            playing?.release.id == catalog.first.id &&
            playing?.status == PreviewStatus.playing;
        return FeaturePage(
          names[i],
          [
            space(24),
            caption('Today, 9:28 AM', center: true),
            space(30),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(onTap: () => profile(i), child: face(i, 36)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bubble(
                        i == 1 ? 'For your walk home' : previews[i],
                        false,
                      ),
                      if (i == 1 || i == 3)
                        Container(
                          width: 223,
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 9),
                          decoration: BoxDecoration(
                            color: panel,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                onTap: () =>
                                    context.go('/home/release/violet-skies'),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: sleeve(0, 195),
                                ),
                              ),
                              space(7),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        label('Violet Skies'),
                                        caption('Nova Lane'),
                                      ],
                                    ),
                                  ),
                                  action(
                                    current ? 'Pause sample' : 'Play sample',
                                    current
                                        ? Icons.pause_circle_outline
                                        : Icons.play_circle_outline,
                                    () => ref
                                        .read(previewPlayerProvider.notifier)
                                        .toggle(catalog.first),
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
            ),
            space(28),
            if (i == 1) bubble('It’s already on repeat!', true),
            for (final text in data.messages[i] ?? <String>[])
              bubble(text, true),
            if (i == 1 || data.messages[i] != null)
              Align(
                alignment: Alignment.centerRight,
                child: caption('Delivered'),
              ),
          ],
          controller: scroll,
          fallback: '/home/messages',
          trailing: action('Conversation options', Icons.more_horiz, () async {
            final n = await choose(
              context,
              'Conversation options',
              ['View profile', 'Invite to playlist'],
              icons: [Icons.person_outline, Icons.group_add_outlined],
            );
            if (!mounted) return;
            if (n == 0) profile(i);
            if (n == 1) context.push('/invite');
          }),
          bottom: Composer(
            'Message',
            send,
            attach: () async {
              final k = await choose(
                context,
                'Share a track',
                catalog.map((e) => e.title).toList(),
              );
              if (k != null && mounted) {
                send('♫  ${catalog[k].title} · ${catalog[k].artist}');
              }
            },
          ),
        );
      case 'person':
        return FeaturePage(
          'Profile',
          [
            space(14),
            Center(child: face(i, 120)),
            space(18),
            label(names[i], size: 27, center: true),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: () => context.push('/library/listeners?who=$i'),
                  child: Text('${37 + i + (followed ? 1 : 0)} followers'),
                ),
                caption('·'),
                TextButton(
                  onPressed: () =>
                      context.push('/library/listeners?who=$i&tab=following'),
                  child: Text('${64 + i} following'),
                ),
              ],
            ),
            space(16),
            Row(
              children: [
                Expanded(
                  child: primary(
                    followed ? 'Following' : 'Follow',
                    () => data.toggle(data.follows, i),
                    secondary: followed,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: primary('Message', () => chat(i), secondary: true),
                ),
              ],
            ),
            space(36),
            label('Public playlists', size: 23),
            space(12),
            for (final (j, name) in lists.indexed)
              featureRow(
                name,
                detail: '${[12, 28, 34][j]} tracks',
                art: sleeve(covers[j]),
                tap: () => context.push('/mix?list=$j'),
              ),
          ],
          tint: const Color(0xff3e2d52),
          trailing: action('Profile options', Icons.more_horiz, () async {
            final result = await choose(context, 'Profile options', [
              'Invite to playlist',
              'Send a message',
            ]);
            if (!mounted) return;
            if (result == 0) context.push('/invite');
            if (result == 1) chat(i);
          }),
        );
      case 'listeners':
        final matches = [
          for (int j = 0; j < names.length; j++)
            if (names[j].toLowerCase().contains(query)) j,
        ];
        if (filter == 1) matches.sort((a, b) => (a + 5) % 6 - (b + 5) % 6);
        return FeaturePage(names[i], [
          pills(
            ['Followers', 'Following'],
            filter,
            (n) => setState(() => filter = n),
          ),
          space(15),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Find a listener',
            ),
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
          ),
          space(16),
          if (matches.isEmpty) caption('No listeners found.'),
          for (final j in matches)
            person(
              j,
              '${5 + j * 3} playlists',
              small(
                data.follows.contains(j) ? 'Following' : 'Follow',
                data.follows.contains(j),
                () => data.toggle(data.follows, j),
              ),
            ),
        ]);
      case 'mix':
        final k = (int.tryParse(widget.params['list'] ?? '') ?? 0).clamp(0, 2);
        return FeaturePage(lists[k], [
          sleeve(covers[k], 165),
          space(20),
          primary(
            'Invite collaborators',
            () => context.push('/invite?list=$k'),
          ),
          space(20),
          for (final j in [covers[k], 0, 1, 7])
            featureRow(
              catalog[j].title,
              detail: catalog[j].artist,
              art: sleeve(j),
              tap: () => context.go('/home/release/${catalog[j].id}'),
            ),
        ]);
      default:
        final k = (int.tryParse(widget.params['list'] ?? '') ?? 0).clamp(0, 2);
        final name = widget.params['name'] ?? lists[k];
        return FeaturePage('Invite collaborators', [
          space(24),
          sleeve(covers[k], 129),
          space(22),
          label(name, center: true, size: 24),
          space(14),
          caption('Anyone you invite can add or reorder tracks.', center: true),
          space(42),
          primary('Copy invite link', () async {
            final uri = Uri.base.replace(
              query: '',
              fragment: GoRouterState.of(context).uri.toString(),
            );
            await Clipboard.setData(ClipboardData(text: uri.toString()));
            if (mounted) notice(context, 'Preview link copied');
          }),
          space(34),
          label('Send to a friend', size: 21),
          space(12),
          for (final j in [1, 2, 3])
            person(
              j,
              '@${names[j].split(' ').first.toLowerCase()}',
              small(
                data.invites.contains('$name/$j') ? 'Invited' : 'Invite',
                !data.invites.contains('$name/$j'),
                () => data.toggle(data.invites, '$name/$j'),
              ),
            ),
        ]);
    }
  }
}
