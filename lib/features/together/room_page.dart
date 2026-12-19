import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../player/preview_player.dart';
import '../library/playlist_page.dart' show promptPlaylistName;
import '../library/playlists.dart';
import '../community/message_media.dart';
import 'room.dart';

const reactions = {
  'heart': ('Love', Icons.favorite_rounded, Color(0xffff91b0)),
  'fire': ('Fire', Icons.local_fire_department_rounded, Color(0xffffae70)),
  'clap': ('Applause', Icons.celebration_rounded, Color(0xffffda78)),
  'note': ('Music', Icons.music_note_rounded, Color(0xff8ae4d4)),
};

class RoomPage extends ConsumerStatefulWidget {
  const RoomPage({super.key, this.join = false, this.invitation});
  final bool join;
  final int? invitation;
  @override
  ConsumerState<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends ConsumerState<RoomPage>
    with WidgetsBindingObserver {
  late final room = Room(ref.read(accountProvider)!);
  final code = TextEditingController();
  final scroll = ScrollController();
  late bool joining = widget.join;
  bool sound = false,
      foreground = true,
      adjusting = false,
      dirty = false,
      leaving = false;
  double? seeking;
  int tab = 0;
  String? loaded, error;
  AudioPlayer? player;
  Timer? poll, ticks;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    room.addListener(update);
    room.sync();
    poll = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (foreground && (room.snapshot != null || room.reconnecting)) {
        room.sync();
      }
    });
    ticks = Timer.periodic(const Duration(milliseconds: 240), (_) {
      if (mounted && room.playing && foreground && !room.reconnecting) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground) {
      room.sync();
    } else {
      unawaited(player?.pause());
    }
  }

  @override
  void dispose() {
    poll?.cancel();
    ticks?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    room.dispose();
    code.dispose();
    scroll.dispose();
    unawaited(player?.dispose());
    super.dispose();
  }

  void update() {
    if (!mounted) return;
    if (room.snapshot == null) {
      sound = false;
      loaded = null;
      tab = 0;
    }
    setState(() {});
    unawaited(align());
  }

  bool get audible =>
      mounted && foreground && !room.reconnecting && room.playing && sound;
  void fail() {
    if (!mounted) return;
    unawaited(player?.pause());
    setState(() {
      sound = false;
      loaded = null;
      error = 'Sound paused on this device. Tap Enable sound to retry.';
    });
  }

  Future<void> align() async {
    if (adjusting) {
      dirty = true;
      return;
    }
    adjusting = true;
    try {
      if (!audible) {
        await player?.pause();
        return;
      }
      final p = player ??= AudioPlayer();
      final current = room.track;
      final id = (current['entry'] ?? current['id']) as String;
      if (loaded != id) {
        await ref.read(previewPlayerProvider.notifier).pause();
        if (!audible) return;
        final uri = resolveRecording(
          current['id'] as String,
          current['previewPath'] as String,
          room.api.endpoint(''),
          ref.read(musicProvider).previews,
        );
        if (kIsWeb && p.audioSource != null) await p.stop();
        if (!audible || (room.track['entry'] ?? room.track['id']) != id) {
          return;
        }
        await p.setUrl(uri.toString()).timeout(const Duration(seconds: 6));
        loaded = id;
      }
      if (!audible || (room.track['entry'] ?? room.track['id']) != id) return;
      final target = room.position;
      if (target >= room.length - 30) return;
      if ((p.position.inMilliseconds - target).abs() > 280 ||
          p.processingState == ProcessingState.completed ||
          !p.playing) {
        await p.seek(Duration(milliseconds: target));
      }
      if (audible &&
          !p.playing &&
          (room.track['entry'] ?? room.track['id']) == id) {
        unawaited(p.play().catchError((Object _) => fail()));
      }
    } catch (_) {
      fail();
    } finally {
      adjusting = false;
      if (mounted && dirty) {
        dirty = false;
        unawaited(align());
      }
    }
  }

  Future<void> act(String key, [Json data = const {}]) async {
    if (room.busy) return;
    final ok = await room.act(key, data);
    if (!mounted) return;
    if (ok && ['play', 'create', 'join', 'redeem'].contains(key)) {
      FocusManager.instance.primaryFocus?.unfocus();
      sound = true;
      error = null;
      code.clear();
      if (key != 'play' && scroll.hasClients) scroll.jumpTo(0);
      update();
    }
    if (ok && (key == 'accept' || key == 'invite')) {
      notice(
        context,
        key == 'accept'
            ? 'Added to Shared playlists.'
            : 'Saved to Shared playlists. Invitations sent.',
      );
    }
    if (!ok && room.message != null) notice(context, room.message!);
  }

  Future<void> exit({bool end = false, bool pop = false}) async {
    if (leaving || room.busy) return;
    if (room.snapshot != null) {
      final question = end
          ? 'End the session for everyone?'
          : room.host && room.people.length > 1
          ? 'Leave and pass hosting to another listener?'
          : 'Leave this session?';
      if (await choose(context, question, [
                end ? 'End session' : 'Leave session',
                'Cancel',
              ]) !=
              0 ||
          !mounted) {
        return;
      }
      leaving = true;
      final done = await room.act(end ? 'end' : 'leave');
      leaving = false;
      if (!done || !mounted) return;
    }
    if (pop && mounted) back(context, '/devices');
  }

  Future<void> add() async {
    final n = await choose(
      context,
      'Add to queue',
      catalog.map((t) => t.title).toList(),
    );
    if (n == null || !mounted) return;
    await act('add', {'track': catalog[n].id});
  }

  Future<void> fromPlaylist() async {
    final lists = ref
        .read(libraryPlaylistsProvider)
        .where((p) => p.releaseIds.isNotEmpty)
        .toList();
    if (lists.isEmpty) {
      notice(context, 'Add songs to a playlist in Your Library first.');
      return;
    }
    final choice = await choose(context, 'Start from playlist', [
      for (final list in lists)
        '${list.name} · ${list.releaseIds.length > 40 ? 'First 40' : list.releaseIds.length} ${list.releaseIds.length == 1 ? 'track' : 'tracks'}',
    ]);
    if (!mounted || choice == null || room.snapshot != null) return;
    final ids = lists[choice].releaseIds;
    await act('create', {
      'track': ids.first,
      'upcoming': ids.skip(1).take(39).toList(),
    });
  }

  Future<void> invite() async {
    final name = await promptPlaylistName(context);
    if (!mounted || name == null || !room.host) return;
    final role = await choose(
      context,
      'Invite connected listeners',
      ['Can view', 'Can edit', 'Cancel'],
      icons: [Icons.visibility_outlined, Icons.edit_outlined, Icons.close],
    );
    if (!mounted || role == null || role == 2 || !room.host) return;
    await act('invite', {
      'name': name,
      'role': role == 1 ? 'editor' : 'viewer',
    });
  }

  void toggleSound() {
    setState(() {
      sound = !sound;
      error = null;
    });
    unawaited(align());
  }

  int art(Json track) => catalog
      .indexWhere((t) => t.id == track['id'])
      .clamp(0, catalog.length - 1);
  String time(int ms) =>
      '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';
  List<Widget> get lobby => [
    space(14),
    sleeve(2, 142),
    space(23),
    label(
      widget.invitation == null ? 'Listen together' : 'You’re invited',
      size: 30,
      center: true,
    ),
    space(10),
    caption(
      'Play the same queue on separate devices. Everyone can add music. The host controls playback.',
      center: true,
    ),
    space(26),
    if (widget.invitation != null && !joining) ...[
      primary(
        'Join invited session',
        room.busy || room.reconnecting
            ? null
            : () => act('redeem', {'message': widget.invitation}),
      ),
      space(10),
      caption(
        'This invitation is for your account and works while the sender is hosting.',
        center: true,
      ),
      space(22),
    ],
    if (!joining) ...[
      primary(
        'Start session',
        room.busy || room.reconnecting
            ? null
            : () => act('create', {'track': catalog.first.id}),
      ),
      space(12),
      primary(
        'Start from playlist',
        room.busy || room.reconnecting ? null : fromPlaylist,
        secondary: true,
      ),
      space(12),
      primary(
        'Join with code',
        () => setState(() => joining = true),
        secondary: true,
      ),
    ] else ...[
      TextField(
        controller: code,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        maxLength: 12,
        decoration: const InputDecoration(
          labelText: 'Session code',
          hintText: 'Enter 10 characters',
        ),
      ),
      space(12),
      primary(
        'Join session',
        room.busy || room.reconnecting
            ? null
            : () {
                final value = code.text.toUpperCase().replaceAll(
                  RegExp(r'[\s-]'),
                  '',
                );
                if (!RegExp(r'^[A-F0-9]{10}$').hasMatch(value)) {
                  notice(context, 'Enter the ten-character session code.');
                  return;
                }
                act('join', {'code': value});
              },
      ),
      TextButton(
        onPressed: () => setState(() => joining = false),
        child: const Text('Back to start'),
      ),
    ],
    space(18),
    caption(
      'Your display name is visible to everyone in this session.',
      center: true,
    ),
    if (!joining)
      TextButton.icon(
        onPressed: () => context.push('/friend-activity'),
        icon: const Icon(Icons.people_alt_outlined),
        label: const Text('Friend activity'),
      ),
  ];
  Widget member(Json person) {
    final id = person['id'],
        host = room.snapshot!['host'] == id,
        self = id == room.user;
    final can = room.host && !self && person['online'] == true;
    return featureRow(
      '${person['name']}${self ? ' (you)' : ''}',
      detail: person['online'] != true
          ? 'Reconnecting'
          : host
          ? 'Host'
          : 'Listener',
      art: reactions[person['reaction']] != null
          ? reactionIcon(person['reaction'])
          : badge(
              host ? Icons.workspace_premium_outlined : Icons.person_outline,
            ),
      end: can
          ? action('Make ${person['name']} host', Icons.swap_horiz, () async {
              if (await choose(context, 'Pass hosting to ${person['name']}?', [
                        'Make host',
                        'Cancel',
                      ]) ==
                      0 &&
                  mounted) {
                await act('transfer', {'listener': id});
              }
            })
          : null,
    );
  }

  Widget reactionIcon(String key) {
    final (name, icon, color) = reactions[key]!;
    return Icon(icon, color: color, semanticLabel: name);
  }

  Future<void> queueOptions(Json item) async {
    final target = item['entry'];
    final at = room.queue.indexWhere((t) => t['entry'] == target);
    final canPromote = at > room.index + 1;
    final choice = await choose(context, item['title'], [
      'Play now',
      if (canPromote) 'Play next',
      'Remove from queue',
    ]);
    if (choice == null || !mounted || !room.host) return;
    final index = room.queue.indexWhere((t) => t['entry'] == target);
    if (index < 0 || index == room.index) return;
    await act(
      choice == 0
          ? 'select'
          : choice == 1 && canPromote
          ? 'moveNext'
          : 'delete',
      {'index': index},
    );
  }

  Widget queueRow(int i) {
    final item = room.queue[i], current = i == room.index;
    final upcoming = i > room.index;
    final count = item['votes'] ?? 0;
    final voted = item['voted'] == true;
    final title = item['title'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          sleeve(art(item), 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(title, color: current ? accent : null),
                caption(
                  current
                      ? (room.playing ? 'Now playing' : 'Selected')
                      : upcoming
                      ? '$count ${count == 1 ? 'vote' : 'votes'}'
                      : 'Played',
                ),
              ],
            ),
          ),
          if (current) const Icon(Icons.graphic_eq, color: accent),
          if (upcoming)
            IconButton(
              tooltip: voted ? 'Remove vote for $title' : 'Vote for $title',
              icon: Icon(
                voted ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                color: voted ? accent : muted,
                size: 21,
              ),
              onPressed: room.busy
                  ? null
                  : () => act('vote', {'entry': item['entry']}),
            ),
          if (!current && room.host)
            action(
              'Options for $title',
              Icons.more_horiz,
              () => queueOptions(item),
            ),
        ],
      ),
    );
  }

  List<Widget> get reactionBar => [
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final key in reactions.keys)
          IconButton.filledTonal(
            style: IconButton.styleFrom(
              backgroundColor: panel,
              minimumSize: const Size.square(48),
            ),
            tooltip: 'React with ${reactions[key]!.$1}',
            onPressed: room.busy ? null : () => act('react', {'reaction': key}),
            icon: ExcludeSemantics(child: reactionIcon(key)),
          ),
      ],
    ),
    space(12),
    if (room.people.any((p) => reactions.containsKey(p['reaction'])))
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final p in room.people)
            if (reactions.containsKey(p['reaction']))
              DecoratedBox(
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      reactionIcon(p['reaction']),
                      const SizedBox(width: 5),
                      Flexible(child: label(p['name'], size: 14)),
                    ],
                  ),
                ),
              ),
        ],
      )
    else
      caption('Send a live reaction', center: true),
  ];

  Widget invitation(Json offer) => Container(
    padding: const EdgeInsets.all(16),
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('Playlist invitation', size: 14, color: accent),
        space(6),
        label(offer['name'], size: 21),
        space(5),
        caption(
          offer['role'] == 'editor'
              ? 'Join as an editor. You can change tracks and order.'
              : 'Join as a viewer. You can listen and follow changes.',
        ),
        space(12),
        Wrap(
          spacing: 12,
          children: [
            FilledButton(
              onPressed: room.busy
                  ? null
                  : () => act('accept', {'offer': offer['id']}),
              child: const Text('Accept'),
            ),
            TextButton(
              onPressed: room.busy
                  ? null
                  : () => act('decline', {'offer': offer['id']}),
              child: const Text('Decline'),
            ),
          ],
        ),
      ],
    ),
  );

  List<Widget> get active {
    final track = room.track;
    final invite = room.snapshot?['code'];
    final host = room.host;
    final i = room.index;
    final length = room.length;
    final position = (seeking ?? room.position.toDouble())
        .clamp(0, length - 1)
        .toDouble();
    return [
      pills(
        ['Playing', 'Queue', 'Listeners'],
        tab,
        (v) => setState(() => tab = v),
      ),
      space(14),
      if (room.snapshot?['offer'] case final Json offer) invitation(offer),
      if (tab == 0) ...[
        if (host && invite != null)
          Container(
            padding: const EdgeInsets.fromLTRB(15, 4, 4, 4),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      caption('Session code'),
                      label(
                        '${invite.substring(0, 5)} ${invite.substring(5)}',
                        size: 18,
                      ),
                    ],
                  ),
                ),
                action('Copy session code', Icons.copy_rounded, () async {
                  await Clipboard.setData(ClipboardData(text: invite));
                  if (mounted) notice(context, 'Session code copied.');
                }),
              ],
            ),
          ),
        space(18),
        sleeve(art(track), 166),
        space(16),
        label(track['title'], size: 26, center: true),
        space(3),
        caption(
          '${room.playing ? 'Playing' : 'Paused'} · ${room.people.length} listening',
          center: true,
        ),
        space(10),
        Row(
          children: [
            caption(time(position.round())),
            Expanded(
              child: Slider(
                min: 0,
                max: (length - 1).toDouble(),
                value: position,
                onChanged: host ? (v) => setState(() => seeking = v) : null,
                onChangeEnd: host
                    ? (v) {
                        seeking = null;
                        act('seek', {'ms': v.round()});
                      }
                    : null,
              ),
            ),
            caption(time(length)),
          ],
        ),
        if (host)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Previous track',
                icon: const Icon(Icons.skip_previous_rounded, size: 34),
                onPressed: i > 0 ? () => act('select', {'index': i - 1}) : null,
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                tooltip: room.playing ? 'Pause session' : 'Play session',
                icon: Icon(
                  room.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 38,
                ),
                onPressed: room.busy
                    ? null
                    : () => act(room.playing ? 'pause' : 'play'),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: 'Next track',
                icon: const Icon(Icons.skip_next_rounded, size: 34),
                onPressed: i < room.queue.length - 1
                    ? () => act('select', {'index': i + 1})
                    : null,
              ),
            ],
          )
        else
          caption('The host controls playback.', center: true),
        if (error != null) ...[space(8), caption(error!, center: true)],
        TextButton.icon(
          onPressed: toggleSound,
          icon: Icon(
            sound ? Icons.volume_up_outlined : Icons.volume_off_outlined,
          ),
          label: Text(sound ? 'Mute this device' : 'Enable sound'),
        ),
        space(8),
        ...reactionBar,
        TextButton.icon(
          onPressed: () async {
            loaded = null;
            await room.sync();
            if (mounted) unawaited(align());
          },
          icon: const Icon(Icons.sync),
          label: const Text('Resync sound'),
        ),
      ] else if (tab == 1) ...[
        label('Session queue', size: 24),
        space(6),
        caption('Everyone can vote. The host chooses what plays next.'),
        space(14),
        primary('Add music', room.busy ? null : add),
        space(12),
        for (var j = 0; j < room.queue.length; j++) queueRow(j),
      ] else ...[
        label('${room.people.length} listening', size: 24),
        if (host) ...[
          space(14),
          primary(
            'Invite via Messages',
            () => inviteFromRoom(
              context,
              ref.read(accountProvider)!,
              room.snapshot!['id'],
            ),
            secondary: true,
          ),
          space(8),
        ],
        for (final p in room.people) member(p),
        if (host) ...[
          space(18),
          label('Keep this queue', size: 20),
          space(6),
          caption(
            'Save each song once in a shared playlist and invite everyone connected. Unanswered invitations expire when a listener leaves.',
          ),
          space(14),
          if ((room.snapshot?['pending'] ?? 0) > 0)
            caption('Waiting for listeners to respond.')
          else if (room.people.where((p) => p['online'] == true).length < 2)
            caption('Share your session code to invite friends.')
          else
            primary('Save and invite', room.busy ? null : this.invite),
        ],
        space(22),
        primary('Leave session', () => exit(), secondary: true),
        if (host) ...[
          space(12),
          primary('End session', () => exit(end: true), secondary: true),
        ],
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => FeaturePage(
    room.snapshot == null
        ? 'Listening session'
        : room.host
        ? 'Hosting session'
        : 'Listening together',
    [
      if (!room.ready) const LinearProgressIndicator(),
      if (room.reconnecting) ...[
        label('Connection lost · Reconnecting…', size: 15, color: accent),
        space(10),
      ] else if (room.message != null) ...[
        Semantics(
          liveRegion: true,
          child: label(room.message!, color: accent, size: 15),
        ),
        space(12),
      ],
      if (room.ready) ...room.snapshot == null ? lobby : active,
    ],
    tint: const Color(0xff432957),
    onBack: () => exit(pop: true),
    controller: scroll,
    trailing: room.snapshot != null
        ? action('Leave room', Icons.logout_rounded, () => exit(pop: true))
        : null,
  );
}
