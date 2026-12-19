import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/content_share_sheet.dart';
import '../../core/widgets/feature_page.dart';
import '../../core/widgets/record_art.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../library/playlist_page.dart';
import '../library/playlists.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import '../shared/shared_playlists.dart';

const listenerPath = '/home/listeners';
const mixSections = ['discover', 'mix', 'edit', 'invites', 'friends'];
const _modes = ['Discover', 'Following', 'Liked'];
const _lavender = Color(0xff473759);
const _sea = Color(0xff184842);
const _pink = Color(0xff5b3244);

List<Json> _rows(Json data, String key) =>
    (data[key] as List? ?? []).cast<Json>();
List<Release> mixTracks(Json mix, List<Release> catalog) {
  final byId = {for (final t in catalog) t.id: t};
  return [for (final id in mix['tracks'] as List) ?byId[id]];
}

String _count(int n) => '$n ${n == 1 ? "song" : "songs"}';
Widget _portrait(Json p, {double radius = 22}) {
  final initials = (p['name'] as String)
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first.toUpperCase())
      .join();
  return CircleAvatar(
    radius: radius,
    backgroundColor: const [
      Color(0xffbcdfd2),
      Color(0xffedd8ff),
      Color(0xffffd7af),
      Color(0xfffac1d5),
    ][(p['id'] as int) % 4],
    child: FittedBox(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: label(initials, color: ink, size: radius * .71),
      ),
    ),
  );
}

class ListenerMixPage extends ConsumerStatefulWidget {
  const ListenerMixPage(this.section, this.params, {super.key});
  final String section;
  final Map<String, String> params;
  @override
  ConsumerState<ListenerMixPage> createState() => _MixState();
}

class _MixState extends ConsumerState<ListenerMixPage> {
  late final account = ref.read(accountProvider);
  late final owner = account?.userId;
  final query = TextEditingController();
  final list = ScrollController();
  int mode = 0, serial = 0;
  bool saving = false, loading = false, sent = false;
  Timer? delay;
  Json? data;
  String? error;
  String get section => widget.section;
  String get title => switch (section) {
    'edit' => 'Feature a mix',
    'mix' => 'Listener mix',
    'friends' => 'Invite friends',
    'invites' => 'Playlist invites',
    _ => 'Listener mixes',
  };
  Json? get mine => data?['mine'];
  Json get me => data!['me'];
  List<Release> get tracks => ref.read(musicProvider).tracks;
  bool get current => mounted && owner == account?.userId;
  @override
  void initState() {
    super.initState();
    if (owner != null) unawaited(load());
  }

  @override
  void dispose() {
    delay?.cancel();
    query.dispose();
    list.dispose();
    super.dispose();
  }

  Future<Json> request(Json input) =>
      account!.api.call('account/mixes', owner: owner, data: input);
  Future<void> load({bool more = false}) async {
    final turn = ++serial;
    final previous = more && data != null ? _rows(data!, 'mixes') : <Json>[];
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await request(switch (section) {
        'mix' => {
          'action': 'detail',
          'who': int.tryParse(widget.params['who'] ?? '') ?? 0,
        },
        'friends' => {
          'action': 'friends',
          'playlist': widget.params['playlist'],
        },
        'invites' => {'action': 'inbox'},
        _ => {
          'action': 'browse',
          'mode': _modes[mode].toLowerCase(),
          'query': query.text.trim(),
          'offset': previous.length,
        },
      });
      if (!current || turn != serial) return;
      if (more && response['me'] != null) {
        response['mixes'] = {
          for (final m in [...previous, ..._rows(response, 'mixes')])
            m['id']: m,
        }.values.toList();
      }
      data = response;
    } catch (e) {
      if (!current || turn != serial) return;
      error = e is ApiFailure
          ? e.message
          : 'Couldn’t open listener mixes. Check your connection.';
      data = null;
    } finally {
      if (mounted && turn == serial) setState(() => loading = false);
    }
  }

  Future<void> open(String path) async {
    await context.push(path);
    if (current && owner != null) await load();
  }

  Future<Json?> change(
    Json input, {
    bool refresh = true,
    String route = 'account/mixes',
  }) async {
    if (saving || !current || owner == null) return null;
    setState(() => saving = true);
    try {
      final response = await account!.api.call(
        route,
        data: input,
        owner: owner,
      );
      if (!current) return null;
      if (refresh) await load();
      return response;
    } catch (e) {
      if (mounted && current) {
        notice(
          context,
          e is ApiFailure
              ? e.message
              : 'Couldn’t save. Check your connection and retry.',
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signed = owner != null && ref.watch(accountProvider)?.userId == owner;
    if (!signed) {
      return FeaturePage(title, [
        space(32),
        const Icon(Icons.people_alt_outlined, color: accent, size: 62),
        space(16),
        label('Find your people', size: 27, center: true),
        space(12),
        caption(
          'Sign in to discover listener mixes and make playlists with friends.',
          center: true,
        ),
        space(26),
        primary('Sign in', () => context.push('/login')),
      ], tint: _lavender);
    }
    if (data == null) {
      return FeaturePage(title, [
        if (error == null)
          const LinearProgressIndicator()
        else ...[
          caption(error!),
          space(14),
          primary('Try again', load),
        ],
      ]);
    }
    if (data!['me'] == null) {
      return FeaturePage(title, [
        space(18),
        label('Choose a community name', size: 25),
        space(12),
        caption(
          'Set up a listener profile to use mixes. You decide who can find your profile.',
        ),
        space(22),
        primary('Set up profile', () => open('/community/settings')),
      ], tint: _lavender);
    }
    if (section == 'edit') {
      return _Editor(
        key: ValueKey(mine?['revision']),
        mix: mine,
        me: me,
        saving: saving,
        refresh: load,
        save: (input) async {
          final result = await change(input, refresh: false);
          if (mounted && current && result != null) {
            notice(
              this.context,
              input['action'] == 'publish'
                  ? 'Your featured mix is live'
                  : 'Mix removed from profile',
            );
            back(this.context, '$listenerPath/discover');
          }
        },
      );
    }
    final tint = switch (section) {
      'mix' => _pink,
      'invites' || 'friends' => _sea,
      _ => _lavender,
    };
    return FeaturePage(
      title,
      [
        if (loading || saving) const LinearProgressIndicator(minHeight: 2),
        ...switch (section) {
          'mix' => detail(data!['mix']),
          'invites' => inbox(),
          'friends' => friends(),
          _ => browse(),
        },
      ],
      controller: list,
      tint: tint,
      trailing: section == 'discover'
          ? action(
              'Playlist invites',
              Icons.mark_email_unread_outlined,
              () => open('$listenerPath/invites'),
            )
          : action('Refresh', Icons.refresh, load),
    );
  }

  List<Widget> browse() {
    final rows = _rows(data!, 'mixes');
    final pending = data!['pending'] as int? ?? 0;
    return [
      pills(_modes, mode, (i) {
        delay?.cancel();
        if (i == mode) return;
        setState(() {
          mode = i;
          query.clear();
        });
        load();
      }, compact: true),
      space(12),
      TextField(
        controller: query,
        maxLength: 60,
        decoration: InputDecoration(
          counterText: '',
          hintText: 'Search listeners or mixes',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: query.text.isEmpty
              ? null
              : action('Clear search', Icons.close, () {
                  query.clear();
                  delay?.cancel();
                  load();
                }),
        ),
        onChanged: (_) {
          serial++;
          delay?.cancel();
          setState(() {});
          delay = Timer(const Duration(milliseconds: 280), load);
        },
      ),
      if (query.text.isEmpty) ...[
        space(12),
        featureRow(
          mine == null ? 'Feature a mix' : mine!['title'],
          detail: mine == null ? 'Pick up to 12 songs' : 'Your featured mix',
          art: mine == null
              ? badge(Icons.add_rounded)
              : PlaylistCover(releases: mixTracks(mine!, tracks)),
          tap: () => open(
            mine == null
                ? '$listenerPath/edit'
                : '$listenerPath/mix?who=$owner',
          ),
          end: action(
            'Edit featured mix',
            Icons.edit_outlined,
            () => open('$listenerPath/edit'),
          ),
        ),
        if (pending > 0)
          featureRow(
            'Playlist invites',
            detail: '$pending waiting',
            art: badge(Icons.mail_outline),
            tap: () => open('$listenerPath/invites'),
          ),
      ],
      space(14),
      label(
        ['Picked by listeners', 'People you follow', 'Liked mixes'][mode],
        size: 23,
      ),
      space(6),
      if (mode == 0 && mine != null)
        caption('Mixes with songs you both picked come first.'),
      space(10),
      if (rows.isEmpty && !loading) ...[
        space(14),
        caption(
          query.text.isNotEmpty
              ? 'No mixes found. Try a different title or handle.'
              : [
                  'No public mixes yet. Feature a mix to get started.',
                  'Follow people to see their featured mixes here.',
                  'Tap the heart on a mix to find it here.',
                ][mode],
        ),
        space(8),
      ],
      for (final m in rows) card(m),
      if (data!['more'] == true)
        primary(
          'Show more',
          loading ? null : () => load(more: true),
          secondary: true,
        ),
      featureRow(
        'Find listeners',
        art: badge(Icons.person_search_outlined),
        tap: () => open('/community/people'),
      ),
      featureRow(
        'Friend activity',
        detail: 'Listen to friends’ recent picks',
        art: badge(Icons.headphones),
        tap: () => open('/friend-activity'),
      ),
      featureRow(
        'Shared playlists',
        art: badge(Icons.library_music_outlined),
        tap: () => open('/library/shared'),
      ),
    ];
  }

  Widget card(Json m) {
    final songs = mixTracks(m, tracks), common = (m['common'] as List).length;
    final tone = Color.lerp(panel, songs.firstOrNull?.color ?? accent, .24)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: tone,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => open("$listenerPath/mix?who=${m['id']}"),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: .32),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 84,
                      child: PlaylistCover(releases: songs),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          label(m['title'], size: 20),
                          space(5),
                          caption("@${m['handle']}"),
                          space(4),
                          label(
                            common > 0
                                ? "${_count(common)} in common"
                                : _count(songs.length),
                            color: accent,
                            size: 13,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                space(12),
                Row(
                  children: [
                    _portrait(m, radius: 14),
                    const SizedBox(width: 8),
                    Expanded(child: label(m['name'], size: 14)),
                    Icon(
                      m['liked'] == true
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: accent,
                      size: 18,
                    ),
                    const SizedBox(width: 5),
                    label("${m['hearts']}", size: 13),
                    const SizedBox(width: 10),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> detail(Json m) {
    final songs = mixTracks(m, tracks);
    final p = data!['profile'] as Json;
    final own = owner == m['id'];
    final id = m['id'] as int;
    final source = 'mix:listener-$id';
    final audio = ref.watch(previewPlayerProvider);
    final selected = ref.watch(previewQueueOrderProvider).source == source;
    final playing = selected && audio?.status == PreviewStatus.playing;
    final currentSong = selected
        ? songs.where((t) => t.id == audio?.release.id).firstOrNull
        : null;
    void play(Release t) => ref
        .read(previewPlayerProvider.notifier)
        .playFrom(t, songs, source: source, title: m['title']);
    return [
      Center(
        child: SizedBox.square(
          dimension: 178,
          child: PlaylistCover(releases: songs),
        ),
      ),
      space(18),
      label(m['title'], size: 28, center: true),
      space(6),
      caption('${_count(songs.length)} · ${m["hearts"]} likes', center: true),
      space(8),
      featureRow(
        m['name'],
        detail: '@${m["handle"]}',
        art: _portrait(m),
        tap: () => open('/community/person?who=$id'),
      ),
      if (p['bio'] != null && p['bio'] != '') caption(p['bio']),
      space(12),
      Wrap(
        spacing: 6,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!own)
            action(
              m['liked'] == true ? 'Unlike mix' : 'Like mix',
              m['liked'] == true ? Icons.favorite : Icons.favorite_border,
              () => change({
                'action': 'heart',
                'who': id,
                'revision': m['revision'],
                'liked': m['liked'] != true,
              }),
            ),
          if (own)
            action(
              'Edit mix',
              Icons.edit_outlined,
              () => open('$listenerPath/edit'),
            ),
          if (songs.isNotEmpty) ...[
            action('Save a copy', Icons.playlist_add, () => saveCopy(m, songs)),
            IconButton.filled(
              tooltip: playing ? 'Pause mix' : 'Play mix',
              onPressed: () => play(currentSong ?? songs.first),
              icon: Icon(
                playing ? Icons.pause : Icons.play_arrow_rounded,
                size: 36,
              ),
            ),
            action(
              'Share mix',
              Icons.ios_share_rounded,
              () => showContentShareSheet(
                context,
                heading: 'Share mix',
                title: m['title'],
                subtitle: 'By @${m["handle"]}',
                artwork: PlaylistCover(releases: songs),
                accent: accent,
                details: '${m["title"]}\nBy @${m["handle"]}',
                linkRoute: '$listenerPath/mix?who=$id',
                caption: 'Profile visibility still applies to the link.',
              ),
            ),
            action(
              'Start a shared copy',
              Icons.group_add_outlined,
              () => collaborate(m, songs),
            ),
          ],
        ],
      ),
      if (!own) ...[
        space(12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 9,
          children: [
            OutlinedButton(
              onPressed: saving
                  ? null
                  : () => change({
                      'action': p['relation'] == 'none' ? 'follow' : 'unfollow',
                      'who': id,
                    }, route: 'account/social'),
              child: Text(switch (p['relation']) {
                'following' => 'Unfollow',
                'pending' => 'Cancel request',
                _ => 'Follow',
              }),
            ),
            if (p['canMessage'] == true)
              OutlinedButton(
                onPressed: () => open('/community/chat?who=$id'),
                child: const Text('Message'),
              ),
          ],
        ),
      ],
      space(12),
      if (songs.isEmpty)
        caption(
          'These songs are no longer available. Edit your mix to replace them.',
        ),
      for (final t in songs)
        featureRow(
          t.title,
          detail:
              t.artist +
              (!own && (m['common'] as List).contains(t.id)
                  ? ' · In common'
                  : ''),
          art: RecordArt(track: t.id, color: t.color, radius: 6),
          tap: () => play(t),
          end: action(
            'Open ${t.title}',
            Icons.chevron_right,
            () => open('/home/release/${t.id}'),
          ),
        ),
      if (!own)
        TextButton(
          onPressed: () => open('/community/person?who=$id'),
          child: const Text('Profile and safety options'),
        ),
    ];
  }

  void saveCopy(Json m, List<Release> songs) {
    final controller = ref.read(playlistsProvider.notifier);
    final id = controller.create(m['title']);
    if (id == null) {
      notice(context, 'Your library is full.');
      return;
    }
    controller.addReleases(id, songs.map((s) => s.id));
    open('/library/playlist/$id');
  }

  Future<void> collaborate(Json m, List<Release> songs) async {
    final confirm = await choose(
      context,
      'Start an independent playlist?',
      ['Create shared copy', 'Cancel'],
      icons: [Icons.group_add_outlined, Icons.close],
    );
    if (!current || confirm != 0) return;
    final created = await change(
      {
        'action': 'create',
        'name': m['title'],
        'releaseIds': songs.map((t) => t.id).toList(),
      },
      refresh: false,
      route: SharedPlaylists.path,
    );
    if (current && created != null) open('/library/shared/${created["id"]}');
  }

  List<Widget> friends() {
    final friends = _rows(data!, 'friends');
    return [
      label('Make a playlist together', size: 25),
      space(8),
      caption(
        'Invite a mutual friend. They’ll have 24 hours to accept. Only the person you choose can join with this invite.',
      ),
      space(18),
      if (friends.isEmpty)
        caption(
          'No eligible friends yet. Follow each other and allow messages to send invitations. Current members are already in the playlist.',
        ),
      for (final p in friends)
        featureRow(
          p['name'],
          detail: p['invitation'] != null
              ? '${roleName(p["role"])} · Pending'
              : '@${p["handle"]}',
          art: _portrait(p),
          end: p['invitation'] == null
              ? action(
                  'Invite ${p["name"]}',
                  Icons.person_add_alt_outlined,
                  () => invite(p),
                )
              : action(
                  'Cancel invite for ${p["name"]}',
                  Icons.close,
                  () => respond(p['invitation'], 'cancel'),
                ),
          tap: p['invitation'] == null ? () => invite(p) : null,
        ),
      space(18),
      primary(
        'Find listeners',
        () => open('/community/people'),
        secondary: true,
      ),
      space(12),
      primary(
        'Playlist invites',
        () => open('$listenerPath/invites'),
        secondary: true,
      ),
    ];
  }

  Future<void> invite(Json p) async {
    final i = await choose(
      context,
      'Invite ${p["name"]} as',
      ['Viewer · Can listen', 'Editor · Can change tracks and title'],
      icons: [Icons.headphones, Icons.edit_outlined],
    );
    if (!current || i == null) return;
    final result = await change({
      'action': 'invite',
      'playlist': widget.params['playlist'],
      'who': p['id'],
      'role': i == 0 ? 'viewer' : 'editor',
    });
    if (mounted && current && result != null) {
      notice(context, 'Invitation sent to ${p["name"]}');
    }
  }

  Future<void> respond(String id, String decision) async {
    final r = await change({
      'action': 'respond',
      'decision': decision,
      'id': id,
    });
    if (current && r?['playlist'] != null) {
      open('/library/shared/${r!["playlist"]}');
    }
  }

  List<Widget> inbox() {
    final rows = _rows(data!, 'invites').where((p) => p['sent'] == sent);
    return [
      pills(
        ['Received', 'Sent'],
        sent ? 1 : 0,
        (i) => setState(() => sent = i == 1),
      ),
      space(14),
      if (rows.isEmpty) ...[
        space(26),
        const Icon(Icons.mail_outline_rounded, color: accent, size: 48),
        space(14),
        label('No pending invites', center: true, size: 23),
        space(10),
        caption(
          'Invitations last 24 hours. Accepted playlists appear in Shared playlists.',
          center: true,
        ),
      ],
      for (final p in rows)
        Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(bottom: 15),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(p['title'], size: 23),
              space(12),
              Row(
                children: [
                  _portrait({...p, 'id': p['peer']}),
                  const SizedBox(width: 10),
                  Expanded(
                    child: label('${sent ? "To" : "From"} ${p["name"]}'),
                  ),
                ],
              ),
              space(14),
              label(
                '${roleName(p["role"])} · ${remaining(p["expires"])}',
                color: accent,
                size: 14,
              ),
              space(8),
              caption(
                p['role'] == 'editor'
                    ? 'Editors can change the title and songs.'
                    : 'Viewers can listen without editing.',
              ),
              space(16),
              if (sent)
                primary(
                  'Cancel invitation',
                  saving ? null : () => respond(p['id'], 'cancel'),
                  secondary: true,
                )
              else ...[
                primary(
                  'Accept invitation',
                  saving ? null : () => respond(p['id'], 'accept'),
                ),
                space(6),
                Center(
                  child: TextButton(
                    onPressed: saving
                        ? null
                        : () => respond(p['id'], 'decline'),
                    child: const Text('Decline'),
                  ),
                ),
              ],
            ],
          ),
        ),
      space(20),
      primary(
        'Shared playlists',
        () => open('/library/shared'),
        secondary: true,
      ),
    ];
  }

  String remaining(String date) {
    final gap = DateTime.parse(date).difference(DateTime.now());
    if (gap.isNegative) return 'Expired';
    if (gap.inHours == 0) return 'Less than 1h left';
    return '${gap.inHours}h left';
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    super.key,
    required this.mix,
    required this.me,
    required this.saving,
    required this.save,
    required this.refresh,
  });
  final Json? mix;
  final Json me;
  final bool saving;
  final Future<void> Function(Json) save;
  final VoidCallback refresh;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final name = TextEditingController(text: widget.mix?['title']);
  late List<Release> selected = widget.mix == null
      ? []
      : mixTracks(widget.mix!, ref.read(musicProvider).tracks);
  String get audience =>
      widget.me['private'] == true || widget.me['listed'] != true
      ? 'Only approved followers can see this mix.'
      : 'Your profile is public and listed. Community members can discover this mix.';
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> import() async {
    final catalog = ref.read(musicProvider).tracks;
    final lists = ref
        .read(libraryPlaylistsProvider)
        .where((p) => playlistReleases(p, catalog).isNotEmpty)
        .toList();
    if (lists.isEmpty) {
      notice(context, 'Add songs to a playlist first.');
      return;
    }
    final index = await choose(context, 'Copy up to 12 songs', [
      for (final p in lists) p.name,
    ]);
    if (index == null || !mounted) return;
    final p = lists[index];
    setState(() {
      selected = playlistReleases(p, catalog).take(12).toList();
      name.text = p.name;
    });
  }

  Future<void> editTracks() async {
    final result = await Navigator.of(context).push<List<Release>>(
      MaterialPageRoute(
        builder: (_) => _TrackPicker(ref.read(musicProvider).tracks, selected),
      ),
    );
    if (mounted && result != null) setState(() => selected = result);
  }

  Future<void> clear() async {
    final answer = await choose(
      context,
      'Remove your featured mix and its likes?',
      ['Remove from profile', 'Cancel'],
    );
    if (answer == 0 && mounted) {
      await widget.save({
        'action': 'unpublish',
        'revision': widget.mix!['revision'],
      });
    }
  }

  Future<void> publish() async {
    final choice = await choose(context, audience, [
      'Publish mix',
      'Keep editing',
    ]);
    if (choice == 0 && mounted) {
      await widget.save({
        'action': 'publish',
        'profileRevision': widget.me['revision'],
        'title': name.text.trim(),
        'tracks': selected.map((t) => t.id).toList(),
        'revision': widget.mix?['revision'] ?? 0,
      });
    }
  }

  @override
  Widget build(BuildContext context) => FeaturePage(
    'Feature a mix',
    [
      if (widget.saving) const LinearProgressIndicator(),
      Center(
        child: SizedBox.square(
          dimension: 126,
          child: PlaylistCover(releases: selected),
        ),
      ),
      space(18),
      TextField(
        controller: name,
        maxLength: 60,
        decoration: const InputDecoration(labelText: 'Mix name'),
        onChanged: (_) => setState(() {}),
      ),
      caption(audience),
      space(6),
      caption(
        'Only the title and selected songs are shared. Your playlist stays separate.',
      ),
      space(14),
      primary(
        'Choose songs',
        widget.saving ? null : editTracks,
        secondary: true,
      ),
      Center(
        child: TextButton.icon(
          onPressed: widget.saving ? null : import,
          icon: const Icon(Icons.library_music_outlined),
          label: const Text('Copy from playlist'),
        ),
      ),
      space(10),
      label('${selected.length} of 12 songs', size: 20),
      space(8),
      for (final (i, t) in selected.indexed)
        featureRow(
          t.title,
          detail: t.artist,
          art: RecordArt(color: t.color, track: t.id, radius: 5),
          end: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i > 0)
                action(
                  'Move ${t.title} up',
                  Icons.keyboard_arrow_up,
                  () => setState(() {
                    selected.insert(i - 1, selected.removeAt(i));
                  }),
                ),
              action(
                'Remove ${t.title}',
                Icons.close,
                () => setState(() => selected.removeAt(i)),
              ),
            ],
          ),
        ),
      if (widget.mix != null) ...[
        space(16),
        primary(
          'Remove featured mix',
          widget.saving ? null : clear,
          secondary: true,
        ),
      ],
    ],
    trailing: action('Reload saved mix', Icons.refresh, widget.refresh),
    tint: _lavender,
    bottom: primary(
      widget.mix == null ? 'Feature on profile' : 'Save changes',
      name.text.trim().isEmpty || selected.isEmpty || widget.saving
          ? null
          : publish,
    ),
  );
}

class _TrackPicker extends StatefulWidget {
  const _TrackPicker(this.catalog, this.picks);
  final List<Release> catalog, picks;
  @override
  State<_TrackPicker> createState() => _TrackPickerState();
}

class _TrackPickerState extends State<_TrackPicker> {
  late final tracks = [...widget.picks];
  String filter = '';
  @override
  Widget build(BuildContext context) {
    final available = widget.catalog.where(
      (t) => '${t.title} ${t.artist}'.toLowerCase().contains(filter),
    );
    return FeaturePage(
      'Choose songs',
      [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Find a song or artist',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => filter = v.trim().toLowerCase()),
        ),
        space(16),
        label('${tracks.length} of 12 selected', color: accent),
        if (available.isEmpty) caption('No songs found.'),
        for (final t in available)
          featureRow(
            t.title,
            detail: t.artist,
            art: RecordArt(track: t.id, color: t.color, radius: 6),
            end: tracks.contains(t)
                ? const Icon(Icons.check_circle, color: accent)
                : const Icon(Icons.add_circle_outline),
            tap: () {
              if (!tracks.contains(t) && tracks.length == 12) {
                notice(context, 'Choose up to 12 songs.');
                return;
              }
              setState(() {
                if (!tracks.remove(t)) tracks.add(t);
              });
            },
          ),
      ],
      tint: _sea,
      bottom: primary('Done', () => Navigator.pop(context, tracks)),
    );
  }
}
