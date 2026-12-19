import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../../core/widgets/filter_field.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import 'organizer.dart';
import 'playlist_page.dart';
import 'playlists.dart';

class OrganizerPage extends ConsumerStatefulWidget {
  const OrganizerPage({super.key});
  @override
  ConsumerState<OrganizerPage> createState() => _OrganizerPageState();
}

class _OrganizerPageState extends ConsumerState<OrganizerPage> {
  String query = '';
  String? folder;
  int filter = 0;

  Future<void> folderActions(String id, String name) async {
    final choice = await choose(
      context,
      name,
      ['Rename folder', 'Delete folder'],
      icons: [Icons.edit_outlined, Icons.delete_outline],
    );
    if (!mounted || choice == null) return;
    if (choice == 0) {
      await _folderPrompt(context, ref, id: id, name: name);
    } else if (await _confirm(
          context,
          'Delete folder?',
          'Your playlists will stay in your library.',
        ) &&
        mounted) {
      ref.read(organizerProvider.notifier).removeFolder(id);
      if (folder == id) setState(() => folder = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final org = ref.watch(organizerProvider);
    final all = ref.watch(libraryPlaylistsProvider);
    final tracks = ref.watch(musicProvider).tracks;
    final visible = all.where((p) {
      final meta = org[p.id];
      if (folder != null && (meta.folder ?? '') != folder) return false;
      if (filter == 1 && !meta.pinned ||
          filter == 2 && meta.rule == null ||
          filter == 3 && meta.rule != null) {
        return false;
      }
      if (query.isEmpty) return true;
      return [
        p.name,
        org.folders[meta.folder] ?? '',
        for (final t in playlistReleases(p, tracks))
          '${t.title} ${t.artist} ${t.genre}',
      ].any((name) => searchKey(name).contains(query));
    }).toList();
    Widget folderCard(String id, String name) {
      final count = all.where((p) => (org[p.id].folder ?? '') == id).length;
      final active = folder == id;
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Material(
          color: active ? tonal : panel,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => folder = active ? null : id),
            child: Container(
              width: (44 + MediaQuery.textScalerOf(context).scale(108))
                  .clamp(152.0, 276.0)
                  .toDouble(),
              padding: const EdgeInsets.fromLTRB(14, 3, 4, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        active
                            ? Icons.folder_open_rounded
                            : Icons.folder_rounded,
                        color: active ? accent : const Color(0xffead7ff),
                        size: 29,
                      ),
                      const Spacer(),
                      if (id != '')
                        action(
                          'Manage $name',
                          Icons.more_horiz,
                          () => folderActions(id, name),
                        )
                      else
                        const SizedBox(height: 48),
                    ],
                  ),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  space(3),
                  Text(
                    '$count ${count == 1 ? 'playlist' : 'playlists'}',
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Playlists'),
        actions: [
          action(
            'New folder',
            Icons.create_new_folder_outlined,
            () => _folderPrompt(context, ref),
          ),
          action('Sort playlists', Icons.sort_rounded, () async {
            final n = await choose(context, 'Sort playlists', [
              for (final s in PlaylistSort.values) s.label,
            ], selected: org.sort.index);
            if (n != null && mounted) {
              ref.read(organizerProvider.notifier).sort(PlaylistSort.values[n]);
            }
          }),
        ],
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          FilterField(
            hint: 'Find in playlists',
            onChanged: (v) => setState(() => query = v),
          ),
          space(10),
          pills(
            ['All', 'Pinned', 'Smart', 'Manual'],
            filter,
            (i) => setState(() => filter = i),
          ),
          space(14),
          Wrap(
            spacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              label('Folders', size: 20),
              TextButton.icon(
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Smart playlist'),
                onPressed: all.length >= maxPlaylists
                    ? null
                    : () => editRule(context, ref, folder: folder),
              ),
            ],
          ),
          space(6),
          if (org.folders.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final e in org.folders.entries)
                    folderCard(e.key, e.value),
                  folderCard('', 'Unfiled'),
                ],
              ),
            )
          else
            featureRow(
              'New folder',
              detail: 'Group playlists by mood or occasion.',
              art: badge(Icons.create_new_folder_outlined),
              tap: () => _folderPrompt(context, ref),
            ),
          space(20),
          Row(
            children: [
              Expanded(
                child: label(
                  org.folders[folder] ??
                      (folder == '' ? 'Unfiled' : 'Playlists'),
                  size: 20,
                ),
              ),
              if (folder != null)
                action(
                  'Clear folder',
                  Icons.close,
                  () => setState(() => folder = null),
                )
              else
                caption(org.sort.label),
            ],
          ),
          space(6),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: caption(
                all.isEmpty
                    ? 'Create your first playlist in Library.'
                    : 'No matching playlists. Try another folder or filter.',
              ),
            ),
          for (final p in visible)
            featureRow(
              p.name,
              detail: [
                if (org[p.id].pinned) 'Pinned',
                if (org[p.id].rule != null) 'Smart',
                ?org.folders[org[p.id].folder],
                playlistSampleCount(p.releaseIds.length),
              ].join(' · '),
              art: PlaylistCover(
                playlistId: p.id,
                releases: playlistReleases(p, tracks),
              ),
              end: action(
                'Organize ${p.name}',
                Icons.more_horiz,
                () => organize(context, ref, p),
              ),
              tap: () => context.push('/library/playlist/${p.id}'),
            ),
        ],
      ),
    );
  }
}

Future<String?> _folderPrompt(
  BuildContext context,
  WidgetRef ref, {
  String? id,
  String? name,
}) async {
  if (id == null && ref.read(organizerProvider).folders.length >= 50) {
    notice(context, 'You can keep up to 50 folders.');
    return null;
  }
  final value = await promptPlaylistName(
    context,
    currentName: name,
    folder: true,
  );
  if (!context.mounted || value == null) return null;
  return ref.read(organizerProvider.notifier).saveFolder(value, id: id);
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String detail,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(title.startsWith('Delete') ? 'Delete' : 'Remove'),
          ),
        ],
      ),
    ) ??
    false;

Future<void> organize(BuildContext context, WidgetRef ref, Playlist p) async {
  final org = ref.read(organizerProvider);
  final meta = org[p.id];
  final choice = await choose(
    context,
    p.name,
    [
      meta.pinned ? 'Unpin playlist' : 'Pin playlist',
      'Move to folder',
      'Change cover',
      if (meta.rule != null) 'Edit rule',
    ],
    icons: [
      Icons.push_pin_outlined,
      Icons.drive_file_move_outlined,
      Icons.image_outlined,
      if (meta.rule != null) Icons.auto_awesome,
    ],
  );
  if (!context.mounted || choice == null) return;
  final edit = ref.read(organizerProvider.notifier);
  switch (choice) {
    case 0:
      edit.pin(p.id);
    case 1:
      final keys = org.folders.keys.toList();
      final pos = await choose(context, 'Move to folder', [
        'New folder',
        'Unfiled',
        ...org.folders.values,
      ], selected: meta.folder == null ? 1 : keys.indexOf(meta.folder!) + 2);
      if (!context.mounted || pos == null) return;
      if (pos == 0) {
        final id = await _folderPrompt(context, ref);
        if (id != null && context.mounted) edit.move(p.id, id);
      } else {
        edit.move(p.id, pos == 1 ? null : keys[pos - 2]);
      }
    case 2:
      final tracks = ref.read(musicProvider).tracks;
      final cover = await Navigator.of(context, rootNavigator: true)
          .push<String>(
            MaterialPageRoute(
              builder: (ctx) => Scaffold(
                appBar: AppBar(title: const Text('Change cover')),
                body: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
                  children: [
                    featureRow(
                      'Automatic',
                      detail: 'Use the tracks in this playlist.',
                      art: PlaylistCover(releases: playlistReleases(p, tracks)),
                      end: meta.cover == null
                          ? const Icon(Icons.check, color: accent)
                          : const SizedBox.shrink(),
                      tap: () => Navigator.pop(ctx, ''),
                    ),
                    space(14),
                    GridView.extent(
                      maxCrossAxisExtent: 155,
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      children: [
                        for (final t in tracks)
                          Tooltip(
                            message: 'Use ${t.title} cover',
                            child: InkWell(
                              onTap: () => Navigator.pop(ctx, t.id),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _art(t),
                                  if (t.id == meta.cover)
                                    const Align(
                                      alignment: Alignment.bottomRight,
                                      child: Padding(
                                        padding: EdgeInsets.all(6),
                                        child: CircleAvatar(
                                          backgroundColor: accent,
                                          radius: 16,
                                          child: Icon(Icons.check, color: ink),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
      if (context.mounted && cover != null) {
        edit.cover(p.id, cover.isEmpty ? null : cover);
      }
    case 3:
      await editRule(context, ref, playlist: p);
  }
}

Widget _art(Release t) => RecordArt(track: t.id, color: t.color, radius: 10);

Future<void> editRule(
  BuildContext context,
  WidgetRef ref, {
  Playlist? playlist,
  String? folder,
}) async {
  final initial = playlist == null
      ? SmartRule.saved
      : ref.read(organizerProvider)[playlist.id].rule;
  if (initial == null) return;
  final result = await Navigator.of(context, rootNavigator: true)
      .push<(SmartRule, String)>(
        MaterialPageRoute(
          builder: (_) => _RuleEditor(initial: initial, name: playlist?.name),
        ),
      );
  if (!context.mounted || result == null) return;
  final controller = ref.read(playlistsProvider.notifier);
  final id = playlist?.id ?? controller.create(result.$2);
  if (id == null) return;
  if (playlist != null) controller.rename(id, result.$2);
  final edit = ref.read(organizerProvider.notifier);
  edit.rule(id, result.$1);
  if (playlist == null) {
    if (folder != null && folder.isNotEmpty) edit.move(id, folder);
    context.push('/library/playlist/$id');
  }
}

class _RuleEditor extends ConsumerStatefulWidget {
  final SmartRule initial;
  final String? name;
  const _RuleEditor({required this.initial, required this.name});
  @override
  ConsumerState<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends ConsumerState<_RuleEditor> {
  late SmartRule rule = widget.initial;
  late String name = widget.name ?? '';
  @override
  Widget build(BuildContext context) {
    final ids = ref.watch(ruleMatchesProvider(rule));
    final tracks = ref.watch(musicProvider).tracks;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name == null ? 'Smart playlist' : 'Edit rule'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          TextFormField(
            initialValue: name,
            maxLength: 60,
            onChanged: (v) => setState(() => name = v),
            decoration: InputDecoration(
              labelText: 'Playlist name',
              hintText: rule.label,
            ),
          ),
          label('Update automatically', size: 20),
          space(6),
          caption('Choose where the tracks come from.'),
          space(12),
          for (final option in SmartRule.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(option.label),
              selected: option == rule,
              trailing: Icon(
                rule == option
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              onTap: () => setState(() => rule = option),
            ),
          space(12),
          primary(
            widget.name == null ? 'Create playlist' : 'Save rule',
            () => Navigator.pop(context, (
              rule,
              name.trim().isEmpty ? rule.label : name.trim(),
            )),
          ),
          space(22),
          label('Preview · ${ids.length}', size: 19),
          space(6),
          if (ids.isEmpty) caption('New matches will appear here.'),
          for (final id in ids.take(5))
            for (final t in tracks.where((t) => t.id == id))
              featureRow(t.title, detail: t.artist, art: _art(t)),
        ],
      ),
    );
  }
}

Future<void> openSelection(BuildContext context, String id) => Navigator.of(
  context,
  rootNavigator: true,
).push<void>(MaterialPageRoute(builder: (_) => _TrackSelection(id: id)));

class _TrackSelection extends ConsumerStatefulWidget {
  final String id;
  const _TrackSelection({required this.id});
  @override
  ConsumerState<_TrackSelection> createState() => _TrackSelectionState();
}

class _TrackSelectionState extends ConsumerState<_TrackSelection> {
  final selected = <String>{};
  Future<void> apply(String action, Set<String> ids) async {
    final lists = ref.read(libraryPlaylistsProvider);
    final org = ref.read(organizerProvider);
    final controller = ref.read(playlistsProvider.notifier);
    final targets = lists
        .where((p) => p.id != widget.id && org[p.id].rule == null)
        .toList();
    String? target;
    bool created = false;
    if (action == 'Remove') {
      if (!await _confirm(
            context,
            'Remove selected tracks?',
            'This only removes them from this playlist.',
          ) ||
          !mounted) {
        return;
      }
    } else {
      final allowNew = lists.length < maxPlaylists;
      if (targets.isEmpty && !allowNew) {
        notice(context, 'No manual playlist available.');
        return;
      }
      final n = await choose(context, '$action to playlist', [
        for (final p in targets) p.name,
        if (allowNew) 'New playlist',
      ]);
      if (!mounted || n == null) return;
      if (n == targets.length) {
        final name = await promptPlaylistName(context);
        if (name == null || !mounted) return;
        target = controller.create(name);
        if (target == null) return;
        created = true;
      } else {
        target = targets[n].id;
      }
    }
    if (!mounted) return;
    final ok = controller.bulk(
      widget.id,
      ids,
      target: target,
      remove: action != 'Copy',
    );
    if (ok) {
      Navigator.pop(context);
    } else {
      if (created) controller.delete(target!);
      notice(context, 'Check the selected tracks and the 100-track limit.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = ref
        .watch(libraryPlaylistsProvider)
        .where((p) => p.id == widget.id)
        .firstOrNull;
    final smart = ref.watch(organizerProvider)[widget.id].rule != null;
    final tracks = list == null
        ? <Release>[]
        : playlistReleases(list, ref.watch(musicProvider).tracks);
    final ids = tracks.map((t) => t.id).toSet();
    final checked = selected.intersection(ids);
    final all = checked.length == tracks.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Select tracks')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              label('${checked.length} selected', size: 18),
              TextButton(
                onPressed: () => setState(() {
                  selected.clear();
                  if (!all) selected.addAll(ids);
                }),
                child: Text(all ? 'Clear selection' : 'Select all'),
              ),
            ],
          ),
          if (smart) caption('Copy matches to a manual playlist.'),
          for (final t in tracks)
            featureRow(
              t.title,
              detail: t.artist,
              art: _art(t),
              end: Icon(
                selected.contains(t.id)
                    ? Icons.check_circle
                    : Icons.circle_outlined,
                color: selected.contains(t.id) ? accent : muted,
              ),
              tap: () => setState(() {
                if (!selected.remove(t.id)) selected.add(t.id);
              }),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            runSpacing: 6,
            children: [
              for (final name in [
                'Copy',
                if (!smart) ...['Move', 'Remove'],
              ])
                FilledButton.tonal(
                  onPressed: checked.isEmpty
                      ? null
                      : () => apply(name, checked),
                  child: Text(name),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
