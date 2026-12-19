import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../library/playlists.dart';

Future<Json?> pickMedia(
  BuildContext context,
  WidgetRef ref,
  String? hostRoom,
) async {
  final choice = await choose(
    context,
    'Share in this chat',
    ['Song', 'Playlist', if (hostRoom != null) 'Listening session'],
    icons: [
      Icons.music_note_rounded,
      Icons.queue_music,
      if (hostRoom != null) Icons.headphones_rounded,
    ],
  );
  if (choice == null || !context.mounted) return null;
  if (choice == 2) return {'type': 'party', 'id': hostRoom};
  if (choice == 0) {
    final tracks = ref.read(musicProvider).tracks;
    final i = await choose(context, 'Choose a song', [
      for (final t in tracks) '${t.title} · ${t.artist}',
    ]);
    if (i == null) return null;
    return {'type': 'song', 'id': tracks[i].id};
  }
  final lists = ref
      .read(libraryPlaylistsProvider)
      .where((p) => p.releaseIds.isNotEmpty)
      .toList();
  if (lists.isEmpty) {
    notice(context, 'Add a song to a playlist before sharing.');
    return null;
  }
  final i = await choose(context, 'Share a playlist copy', [
    for (final l in lists) '${l.name} · ${l.releaseIds.length}',
  ]);
  if (i == null) return null;
  return {
    'type': 'playlist',
    'name': lists[i].name,
    'tracks': lists[i].releaseIds,
  };
}

String attachmentTitle(Json media) => switch (media['type']) {
  'playlist' => media['name'],
  'party' => 'Listening session',
  _ => catalog.where((t) => t.id == media['id']).firstOrNull?.title ?? 'Song',
};
String mediaCaption(Json data) => switch (data['type']) {
  'playlist' => 'Playlist · ${(data['tracks'] as List).length} songs',
  'party' => 'Listen together',
  _ => catalog.where((t) => t.id == data['id']).firstOrNull?.artist ?? 'Song',
};
String defaultBody(Json data) => switch (data['type']) {
  'playlist' => 'Shared playlist · ${data['name']}',
  'party' => 'Join my listening session',
  _ => 'Shared song · ${attachmentTitle(data)}',
};

class AttachmentCard extends StatelessWidget {
  const AttachmentCard(
    this.data, {
    super.key,
    this.message,
    this.mine = false,
    this.remove,
  });
  final Json data;
  final int? message;
  final bool mine;
  final VoidCallback? remove;
  @override
  Widget build(BuildContext context) {
    final party = data['type'] == 'party';
    final playlist = data['type'] == 'playlist';
    final track = playlist ? (data['tracks'] as List).firstOrNull : data['id'];
    final i = catalog.indexWhere((t) => t.id == track);
    final tap = remove != null
        ? null
        : () {
            if (party) {
              context.push(mine ? '/session' : '/session?message=$message');
            } else if (playlist) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => MessagePlaylist(data)),
              );
            } else {
              context.push('/home/release/$track');
            }
          };
    final card = Material(
      color: const Color(0xff302b39),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 6, 12),
          child: Row(
            children: [
              if (party)
                badge(Icons.headphones_rounded)
              else if (i >= 0)
                sleeve(i, 42)
              else
                badge(Icons.album_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label(attachmentTitle(data), color: Colors.white, size: 15),
                    space(3),
                    label(
                      party
                          ? (mine ? 'Open session' : 'View invitation')
                          : mediaCaption(data),
                      size: 13,
                      color: accent,
                      weight: FontWeight.w500,
                    ),
                  ],
                ),
              ),
              if (remove != null)
                action('Remove attachment', Icons.close, remove!)
              else
                const Icon(Icons.chevron_right, color: accent),
            ],
          ),
        ),
      ),
    );
    if (tap == null) return card;
    final description = party
        ? (mine ? 'Open session' : 'View invitation')
        : mediaCaption(data);
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      onTap: tap,
      label: '${attachmentTitle(data)} · $description',
      child: card,
    );
  }
}

class MessagePlaylist extends ConsumerWidget {
  const MessagePlaylist(this.data, {super.key});
  final Json data;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(musicProvider).tracks;
    final items = [
      for (final id in data['tracks'] as List)
        ?tracks.where((t) => t.id == id).firstOrNull,
    ];
    final title = data['name'] as String;
    return FeaturePage('Shared playlist', [
      space(12),
      if (items.isNotEmpty)
        sleeve(
          catalog
              .indexWhere((t) => t.id == items.first.id)
              .clamp(0, catalog.length - 1),
          156,
        ),
      space(18),
      label(title, size: 29, center: true),
      space(6),
      caption('${items.length} available · A copy from Messages', center: true),
      space(22),
      primary(
        'Save a copy',
        items.isEmpty
            ? null
            : () {
                final lists = ref.read(playlistsProvider.notifier);
                final id = lists.create(title);
                if (id == null) {
                  notice(
                    context,
                    'Your library is full. Remove a playlist first.',
                  );
                  return;
                }
                lists.addReleases(id, items.map((t) => t.id));
                Navigator.of(context).pop();
                notice(context, 'Saved $title to Your Library.');
              },
      ),
      space(18),
      for (final t in items)
        featureRow(
          t.title,
          detail: t.artist,
          art: sleeve(
            catalog
                .indexWhere((item) => item.id == t.id)
                .clamp(0, catalog.length - 1),
          ),
          tap: () => context.push('/home/release/${t.id}'),
        ),
    ], tint: const Color(0xff493458));
  }
}

Future<void> inviteFromRoom(
  BuildContext context,
  AccountController account,
  String room,
) async {
  final owner = account.userId;
  if (owner == null) return;
  try {
    final response = await account.api.call(
      'account/social?view=inbox',
      owner: owner,
    );
    if (!context.mounted) return;
    if (response['me'] == null) {
      await context.push('/community/settings');
      return;
    }
    final people = (response['rows'] as List).cast<Json>();
    if (people.isEmpty) {
      notice(context, 'Start a conversation in Messages to invite a listener.');
      return;
    }
    final pick = await choose(context, 'Send a session invitation', [
      for (final p in people) '${p['name']} · @${p['handle']}',
    ]);
    if (pick == null || !context.mounted || account.userId != owner) return;
    final person = people[pick];
    final attachment = {'type': 'party', 'id': room};
    await account.api.call(
      'account/social',
      owner: owner,
      data: {
        'action': 'message',
        'who': person['id'],
        'nonce': const Uuid().v4(),
        'attachment': attachment,
        'body': defaultBody(attachment),
      },
    );
    if (context.mounted) {
      notice(context, 'Invitation sent to ${person['name']}.');
    }
  } catch (e) {
    if (context.mounted) {
      notice(
        context,
        e is ApiFailure ? e.message : 'Couldn’t send the invitation.',
      );
    }
  }
}
