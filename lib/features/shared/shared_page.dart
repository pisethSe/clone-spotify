import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../library/playlist_page.dart';
import '../library/playlists.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import 'shared_playlists.dart';

typedef _Choice = ({
  String value,
  String title,
  String? subtitle,
  IconData icon,
});
_Choice _choice(
  String value,
  String title,
  IconData icon, [
  String? subtitle,
]) => (value: value, title: title, icon: icon, subtitle: subtitle);

class SharedPage extends ConsumerStatefulWidget {
  const SharedPage({super.key, this.id});
  final String? id;
  @override
  ConsumerState<SharedPage> createState() => _SharedPageState();
}

class _SharedPageState extends ConsumerState<SharedPage> {
  SharedPlaylists? service;
  List<SharedMix>? items;
  Timer? timer;
  String? error;
  bool saving = false, reading = false;
  int serial = 0;
  bool get detail => widget.id != null;
  static const muted = TextStyle(color: SidewaveColors.muted);
  static const strong = TextStyle(fontWeight: FontWeight.w800);

  @override
  void initState() {
    super.initState();
    final account = ref.read(accountProvider);
    if (account == null || !account.signedIn) return;
    service = SharedPlaylists(account);
    unawaited(refresh());
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!saving &&
          !reading &&
          ModalRoute.of(context)?.isCurrent == true &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed)) {
        unawaited(refresh(background: true));
      }
    });
  }

  @override
  void dispose() {
    serial++;
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh({bool background = false}) async {
    if (service == null) return;
    final current = ++serial;
    reading = true;
    try {
      final next = await service!.load(widget.id);
      if (!mounted || current != serial) return;
      setState(() {
        items = next;
        if (!background) error = null;
      });
    } catch (e) {
      if (!mounted || current != serial) return;
      setState(() {
        if (e is ApiFailure && [401, 403, 404].contains(e.status)) items = [];
        error = e is ApiFailure
            ? e.message
            : 'Couldn’t refresh. Check your connection.';
      });
    } finally {
      if (current == serial) reading = false;
    }
  }

  Future<void> open(String id) async {
    await context.push('/library/shared/$id');
    if (mounted) await refresh();
  }

  Future<void> submit(Json data) async {
    if (!mounted || saving || service == null) return;
    serial++;
    reading = false;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await service!.send(data);
      if (!mounted) return;
      switch (data['action']) {
        case 'join':
        case 'create':
          setState(() => saving = false);
          await open(result['id'] as String);
        case 'leave':
        case 'delete':
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/library/shared');
          }
        default:
          await refresh();
          if (mounted && result['code'] is String) {
            setState(() => saving = false);
            await showDialog<void>(
              context: context,
              builder: (context) => _CodeDialog(
                code: result['code'] as String,
                role: data['role'] as String,
              ),
            );
          }
      }
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiFailure
          ? e.message
          : 'Unable to confirm this change. Refresh before trying again.';
      if (detail) await refresh();
      if (mounted) {
        setState(() => error = message);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<String?> choose(String title, List<_Choice> choices) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: SidewaveColors.panel,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                title,
                style: Theme.of(ctx).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            for (final choice in choices)
              ListTile(
                leading: Icon(choice.icon, color: SidewaveColors.highlight),
                title: Text(choice.title, style: strong),
                subtitle: choice.subtitle == null
                    ? null
                    : Text(choice.subtitle!),
                onTap: () => Navigator.pop(ctx, choice.value),
              ),
          ],
        ),
      ),
    );
  }

  Future<bool> confirm(String title, String description, String action) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: Text(description),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  action,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> create({Playlist? copy}) async {
    final name = copy?.name ?? await promptPlaylistName(context);
    if (name == null || !mounted) return;
    final visible = ref.read(musicProvider).tracks.map((r) => r.id).toSet();
    await submit({
      'action': 'create',
      'name': name,
      'releaseIds':
          copy?.releaseIds.where(visible.contains).toList() ?? <String>[],
    });
  }

  Future<void> join() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _JoinDialog(),
    );
    if (code != null) await submit({'action': 'join', 'code': code});
  }

  Future<void> invite(SharedMix mix) async {
    final role = await choose('Invite a listener', [
      _choice(
        'editor',
        'Editor',
        Icons.edit_outlined,
        'Can rename, add, remove and reorder tracks.',
      ),
      _choice(
        'viewer',
        'Viewer',
        Icons.headphones_rounded,
        'Can listen and see members.',
      ),
    ]);
    if (role != null) await submit(mix.command('invite', {'role': role}));
  }

  Future<void> memberOptions(SharedMix mix, Member member) async {
    final role = member.role == 'editor' ? 'viewer' : 'editor';
    final action = await choose(member.name, [
      _choice('role', 'Make $role', Icons.manage_accounts_outlined),
      _choice('remove', 'Remove member', Icons.person_remove_outlined),
    ]);
    if (!mounted || action == null) return;
    if (action == 'remove' &&
        !await confirm(
          'Remove ${member.name}?',
          'They will lose access to this playlist.',
          'Remove',
        )) {
      return;
    }
    await submit(
      mix.command(action, {
        'member': member.id,
        if (action == 'role') 'role': role,
      }),
    );
  }

  Future<void> addTrack(SharedMix mix, List<Release> available) async {
    final id = await choose('Add a track', [
      for (final song in available)
        _choice(song.id, song.title, Icons.add_circle_outline, song.artist),
    ]);
    if (id != null) await submit(mix.edit(order: [...mix.tracks, id]));
  }

  Future<void> trackMenu(SharedMix mix, int index, String title) async {
    final action = await choose(title, [
      if (index > 0) _choice('up', 'Move up', Icons.arrow_upward_rounded),
      if (index + 1 < mix.tracks.length)
        _choice('down', 'Move down', Icons.arrow_downward_rounded),
      _choice('remove', 'Remove track', Icons.remove_circle_outline),
    ]);
    if (action == null || !mounted) return;
    final ids = mix.tracks.toList();
    final song = ids.removeAt(index);
    if (action == 'remove') {
      if (!await confirm(
        'Remove track?',
        'Remove $title from the playlist for everyone?',
        'Remove',
      )) {
        return;
      }
    } else {
      ids.insert(index + (action == 'up' ? -1 : 1), song);
    }
    await submit(mix.edit(order: ids));
  }

  @override
  Widget build(BuildContext context) {
    final tracks = ref.watch(musicProvider).tracks;
    final guest = service == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(detail ? 'Shared playlist' : 'Shared playlists'),
        actions: [
          if (!guest && !detail)
            IconButton(
              tooltip: 'Playlist invites',
              onPressed: () async {
                await context.push('/home/listeners/invites');
                if (mounted) await refresh();
              },
              icon: const Icon(Icons.mail_outline),
            ),
          if (!guest)
            IconButton(
              tooltip: 'Refresh playlists',
              onPressed: saving ? null : () => refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: guest
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const _SharedBanner(
                  title: 'Make a mix together',
                  caption: 'Sign in to create a playlist or use a friend’s invitation code.',
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => context.push('/login'),
                  child: const Text('Sign in'),
                ),
              ],
            )
          : Column(
              children: [
                if (saving || (items == null && error == null))
                  const LinearProgressIndicator(minHeight: 2),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            error!,
                            style: const TextStyle(color: SidewaveColors.gold),
                          ),
                        ),
                        TextButton(
                          onPressed: saving ? null : () => refresh(),
                          child: const Text('Refresh'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => saving ? Future.value() : refresh(),
                    child: AbsorbPointer(
                      absorbing: saving,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                        children: [
                          if (items != null && !detail) ...overview(tracks),
                          if (items != null && detail && items!.isNotEmpty)
                            ...contents(items!.first, tracks),
                          if (detail && items?.isEmpty == true)
                            TextButton(
                              onPressed: () => context.go('/library/shared'),
                              child: const Text('Back to shared playlists'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> overview(List<Release> tracks) {
    final personal = ref.watch(libraryPlaylistsProvider);
    return [
      const _SharedBanner(
        title: 'Make a mix together',
        caption: 'Start a playlist or join one with an invite code.',
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create'),
              onPressed: () => create(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.link_rounded),
              label: const Text('Join'),
              onPressed: join,
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      heading('Your shared playlists'),
      if (items!.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Playlists you create or join will appear here.',
            style: muted,
          ),
        ),
      for (final mix in items!)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: SizedBox.square(
            dimension: 48,
            child: PlaylistCover(releases: tracksFor(mix, tracks)),
          ),
          title: Text(mix.name, style: strong),
          subtitle: Text(
            '${roleName(mix.role)} · ${trackCount(mix.tracks.length)}',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => open(mix.id),
        ),
      if (personal.isNotEmpty) ...[
        const SizedBox(height: 16),
        heading('Start from a private playlist'),
        const Text(
          'Copy available tracks. Your original stays private.',
          style: muted,
        ),
        for (final p in personal)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.copy_all_outlined),
            title: Text(p.name),
            trailing: const Text(
              'Copy',
              style: TextStyle(color: SidewaveColors.highlight),
            ),
            onTap: () async {
              if (await confirm('Make a shared copy?', p.name, 'Copy') &&
                  mounted) {
                await create(copy: p);
              }
            },
          ),
      ],
    ];
  }

  String trackCount(int n) => '$n ${n == 1 ? 'track' : 'tracks'}';
  List<Release> tracksFor(SharedMix mix, List<Release> tracks) => [
    for (final id in mix.tracks) ?tracks.where((r) => r.id == id).firstOrNull,
  ];
  Widget heading(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w800),
    ),
  );

  List<Widget> contents(SharedMix mix, List<Release> tracks) {
    final available = tracks
        .where((track) => !mix.tracks.contains(track.id))
        .toList();
    final songs = {for (final track in tracks) track.id: track};
    final current = ref.watch(previewPlayerProvider);
    final playing =
        ref.watch(previewQueueOrderProvider).source == 'shared:${mix.id}' &&
            current?.status == PreviewStatus.playing
        ? current?.release.id
        : null;
    final owner = mix.owner;
    final editable = mix.editable;
    return [
      _SharedBanner(
        title: mix.name,
        caption: '${roleName(mix.role)} · ${trackCount(mix.tracks.length)}',
        cover: PlaylistCover(releases: tracksFor(mix, tracks)),
      ),
      const SizedBox(height: 12),
      if (editable)
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (owner)
              FilledButton.icon(
                onPressed: () => invite(mix),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Invite'),
              ),
            if (owner)
              TextButton.icon(
                onPressed: () async {
                  await context.push(
                    '/home/listeners/friends?playlist=${mix.id}',
                  );
                  if (mounted) await refresh();
                },
                icon: const Icon(Icons.people_outline),
                label: const Text('Invite friends'),
              ),
            TextButton.icon(
              onPressed: () async {
                final name = await promptPlaylistName(
                  context,
                  currentName: mix.name,
                );
                if (name != null && name != mix.name) {
                  await submit(mix.edit(title: name));
                }
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Rename'),
            ),
          ],
        ),
      Row(
        children: [
          Expanded(child: heading('Tracks')),
          if (editable && available.isNotEmpty && mix.tracks.length < 100)
            TextButton.icon(
              onPressed: () => addTrack(mix, available),
              icon: const Icon(Icons.add),
              label: const Text('Add track'),
            ),
        ],
      ),
      if (mix.tracks.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Text('No tracks yet.', style: muted),
        ),
      for (final (i, id) in mix.tracks.indexed)
        ListTile(
          key: ValueKey(id),
          contentPadding: EdgeInsets.zero,
          leading: SizedBox.square(
            dimension: 44,
            child: songs[id] == null
                ? const Icon(Icons.music_off_rounded)
                : Stack(
                    children: [
                      Positioned.fill(
                        child: RecordArt(
                          track: id,
                          color: songs[id]!.color,
                          radius: 6,
                        ),
                      ),
                      if (playing == id)
                        const Positioned.fill(
                          child: ColoredBox(
                            color: Colors.black54,
                            child: Icon(Icons.pause_rounded),
                          ),
                        ),
                    ],
                  ),
          ),
          title: Text(
            songs[id]?.title ?? 'Unavailable track',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: playing == id ? SidewaveColors.highlight : null,
            ),
          ),
          subtitle: Text(
            songs[id]?.artist ?? 'Unavailable in this catalog',
            style: muted,
          ),
          onTap: songs[id] == null
              ? null
              : () => ref
                    .read(previewPlayerProvider.notifier)
                    .playFrom(
                      songs[id]!,
                      tracksFor(mix, tracks),
                      source: 'shared:${mix.id}',
                      title: mix.name,
                    ),
          trailing: editable
              ? IconButton(
                  tooltip: 'Options for ${songs[id]?.title ?? id}',
                  icon: const Icon(Icons.more_horiz),
                  onPressed: () =>
                      trackMenu(mix, i, songs[id]?.title ?? 'this track'),
                )
              : null,
        ),
      const SizedBox(height: 18),
      heading('Members · ${mix.members.length}'),
      for (final member in mix.members)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: member.role == 'owner'
                ? SidewaveColors.gold
                : SidewaveColors.highlight,
            foregroundColor: SidewaveColors.ink,
            child: Text(
              member.name.isEmpty
                  ? '?'
                  : member.name.characters.first.toUpperCase(),
              style: strong,
            ),
          ),
          title: Text(
            '${member.name}${member.id == service?.user ? ' (you)' : ''}',
            style: strong,
          ),
          subtitle: Text(roleName(member.role)),
          trailing: owner && member.role != 'owner'
              ? IconButton(
                  tooltip: 'Manage ${member.name}',
                  icon: const Icon(Icons.more_horiz),
                  onPressed: () => memberOptions(mix, member),
                )
              : null,
        ),
      if (owner && mix.invites.isNotEmpty) ...[
        const SizedBox(height: 12),
        heading('Pending invitations'),
        for (final v in mix.invites)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${roleName(v.role)} invitation'),
            subtitle: Text(
              'Expires ${MaterialLocalizations.of(context).formatShortDate(v.expires)} · ${TimeOfDay.fromDateTime(v.expires).format(context)}',
            ),
            trailing: TextButton(
              onPressed: () async {
                if (await confirm(
                  'Cancel invitation?',
                  'The code will stop working.',
                  'Revoke',
                )) {
                  await submit(mix.command('revoke', {'inviteId': v.id}));
                }
              },
              child: const Text('Revoke'),
            ),
          ),
      ],
      const SizedBox(height: 18),
      const Divider(),
      TextButton(
        onPressed: () async {
          final label = owner ? 'Delete' : 'Leave';
          if (await confirm(
            '$label playlist?',
            owner
                ? 'Everyone will lose access. This can’t be undone.'
                : 'You’ll need a new invitation to come back.',
            label,
          )) {
            await submit(mix.command(owner ? 'delete' : 'leave'));
          }
        },
        child: Text(
          owner ? 'Delete shared playlist' : 'Leave playlist',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    ];
  }
}

class _SharedBanner extends StatelessWidget {
  const _SharedBanner({required this.title, required this.caption, this.cover});
  final String title, caption;
  final Widget? cover;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        colors: [Color(0xff533a6c), Color(0xff2a2138)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 25,
                  height: 1.1,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                caption,
                style: const TextStyle(color: Color(0xffe3d2ee), height: 1.3),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox.square(
          dimension: 80,
          child:
              cover ??
              const Stack(
                children: [
                  Positioned(
                    top: 0,
                    right: 0,
                    width: 58,
                    height: 58,
                    child: RecordArt(color: Color(0xfff0afcb), rotation: .13),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    width: 58,
                    height: 58,
                    child: RecordArt(
                      color: SidewaveColors.highlight,
                      rotation: -.14,
                    ),
                  ),
                ],
              ),
        ),
      ],
    ),
  );
}

class _JoinDialog extends StatefulWidget {
  const _JoinDialog();
  @override
  State<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends State<_JoinDialog> {
  String code = '';
  String? error;
  void join() {
    if (!RegExp(r'^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$')
        .hasMatch(code)) {
      setState(() => error = 'Enter the full invitation code.');
      return;
    }
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Join playlist'),
    content: TextField(
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(labelText: 'Invite code', errorText: error),
      onChanged: (s) => code = s.trim(),
      onSubmitted: (_) => join(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: join, child: const Text('Join playlist')),
    ],
  );
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.code, required this.role});
  final String code, role;
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  String label = 'Copy code';
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('${roleName(widget.role)} invitation'),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Share this code with one listener. It expires in 24 hours and won’t be shown again.',
        ),
        const SizedBox(height: 14),
        SelectableText(
          widget.code,
          style: const TextStyle(
            color: SidewaveColors.highlight,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Done'),
      ),
      FilledButton(
        onPressed: () async {
          try {
            await Clipboard.setData(ClipboardData(text: widget.code));
            if (mounted) setState(() => label = 'Copied');
          } catch (_) {
            if (mounted) setState(() => label = 'Select code above');
          }
        },
        child: Text(label),
      ),
    ],
  );
}
