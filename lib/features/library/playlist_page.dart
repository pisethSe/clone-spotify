import '../catalog/music_catalog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/filter_field.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/sample_editor.dart';
import '../catalog/catalog.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import '../player/queue_actions.dart';
import 'playlists.dart';
import 'organizer.dart';
import 'organizer_page.dart';

String playlistSampleCount(int count) =>
    '$count ${count == 1 ? 'sample' : 'samples'}';

class PlaylistCover extends ConsumerWidget {
  const PlaylistCover({super.key, required this.releases, this.playlistId});
  final String? playlistId;

  final List<Release> releases;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (playlistId != null) {
      final custom = ref
          .watch(organizerProvider)[playlistId!]
          .art(ref.watch(musicProvider).tracks);
      if (custom != null) {
        return RecordArt(track: custom.id, color: custom.color, radius: 12);
      }
    }
    if (releases.length >= 4) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            for (var row = 0; row < 2; row++)
              Expanded(
                child: Row(
                  children: [
                    for (var column = 0; column < 2; column++)
                      Expanded(
                        child: RecordArt(
                          track: releases[row * 2 + column].id,
                          color: releases[row * 2 + column].color,
                          radius: 0,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    if (releases.isNotEmpty) {
      return RecordArt(
        track: releases.first.id,
        color: releases.first.color,
        radius: 14,
        rotation: -.25,
      );
    }
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6A4C81), SidewaveColors.panel],
        ),
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: .38,
          child: FittedBox(
            child: Icon(
              Icons.queue_music_rounded,
              color: SidewaveColors.highlight,
            ),
          ),
        ),
      ),
    );
  }
}

class PlaylistPage extends ConsumerWidget {
  const PlaylistPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlist = ref
        .watch(libraryPlaylistsProvider)
        .where((item) => item.id == id)
        .firstOrNull;
    final releases = playlist == null
        ? const <Release>[]
        : playlistReleases(playlist, ref.watch(musicProvider).tracks);
    final active = ref.watch(previewPlayerProvider);
    final player = ref.read(previewPlayerProvider.notifier);

    void goBack() => context.canPop() ? context.pop() : context.go('/library');

    Future<void> addSamples() async {
      if (playlist == null) return;
      final selected = await showModalBottomSheet<List<String>>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) => _SamplePicker(
          existing: playlist.releaseIds,
          saved: ref.read(savedReleasesProvider),
        ),
      );
      if (context.mounted && selected != null) {
        ref.read(playlistsProvider.notifier).addReleases(id, selected);
      }
    }

    if (playlist == null) {
      return Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: goBack),
          title: const Text('Playlist'),
        ),
        body: Center(
          child: TextButton(
            onPressed: goBack,
            child: const Text('Playlist unavailable · Back to Library'),
          ),
        ),
      );
    }

    final style = ref.watch(organizerProvider)[id];
    final smart = style.rule != null;
    final empty = releases.isEmpty;
    final source = 'playlist:$id';
    final selected = ref.watch(previewQueueOrderProvider).source == source;
    void play(Release release) => player.playFrom(
      release,
      releases,
      source: source,
      title: playlist.name,
    );
    final lead = !selected
        ? releases.firstOrNull
        : releases
                  .where((release) => release.id == active?.release.id)
                  .firstOrNull ??
              releases.firstOrNull;
    final playing =
        selected &&
        lead?.id == active?.release.id &&
        active?.status == PreviewStatus.playing;
    final loading =
        lead?.id == active?.release.id &&
        active?.status == PreviewStatus.loading;
    final tint = Color.lerp(
      SidewaveColors.panel,
      style.art(ref.watch(musicProvider).tracks)?.color ??
          releases.firstOrNull?.color ??
          SidewaveColors.highlight,
      empty ? .15 : .28,
    )!;

    Future<void> openOptions() async {
      final action = await _showActions(
        context,
        title: playlist.name,
        actions: [
          if (!smart)
            (
              value: _PlaylistAction.edit,
              label: 'Edit playlist',
              icon: Icons.tune_rounded,
            ),
          (
            value: _PlaylistAction.rename,
            label: 'Rename playlist',
            icon: Icons.edit_outlined,
          ),
          (
            value: _PlaylistAction.delete,
            label: 'Delete playlist',
            icon: Icons.delete_outline_rounded,
          ),
        ],
      );
      if (!context.mounted || action == null) return;
      switch (action) {
        case _PlaylistAction.edit:
          await Navigator.of(context, rootNavigator: true).push<void>(
            MaterialPageRoute(
              fullscreenDialog: true,
              builder: (pageContext) => SampleEditor(
                original: releases,
                defaultOrder: releases,
                playlistName: playlist.name,
                nameLimit: maxPlaylistNameLength,
                onClose: () => Navigator.pop(pageContext),
                onSave: (name, samples) {
                  ref.read(playlistsProvider.notifier).edit(id, name, samples);
                  Navigator.pop(pageContext);
                },
              ),
            ),
          );
        case _PlaylistAction.rename:
          final name = await promptPlaylistName(
            context,
            currentName: playlist.name,
          );
          if (context.mounted && name != null) {
            ref.read(playlistsProvider.notifier).rename(id, name);
          }
        case _PlaylistAction.delete:
          if (await _confirmDelete(context, playlist.name) && context.mounted) {
            ref.read(playlistsProvider.notifier).delete(id);
            goBack();
          }
      }
    }

    Future<void> openTrackOptions(Release release) async {
      final action = await _showActions(
        context,
        title: release.title,
        actions: [
          (
            value: 'next',
            label: 'Play next',
            icon: Icons.queue_play_next_rounded,
          ),
          (
            value: 'add',
            label: 'Add to queue',
            icon: Icons.playlist_add_rounded,
          ),
          if (!smart)
            (
              value: 'remove',
              label: 'Remove from playlist',
              icon: Icons.remove_circle_outline_rounded,
            ),
        ],
      );
      if (!context.mounted || action == null) return;
      if (action == 'next' || action == 'add') {
        enqueueTrack(context, ref, release, next: action == 'next');
      } else if (action == 'remove') {
        ref.read(playlistsProvider.notifier).removeRelease(id, release.id);
      }
    }

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            playlist.name,
            style: Theme.of(context).textTheme.headlineLarge
                ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.9),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          [
            if (smart) style.rule!.label,
            playlistSampleCount(releases.length),
          ].join(' · '),
          style: const TextStyle(color: SidewaveColors.muted),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: goBack),
        backgroundColor: tint,
        scrolledUnderElevation: 0,
        toolbarHeight: 48,
        actions: [
          IconButton(
            tooltip: 'Organize playlist',
            icon: const Icon(Icons.folder_copy_outlined),
            onPressed: () => organize(context, ref, playlist),
          ),
          if (!empty)
            IconButton(
              tooltip: 'Select tracks',
              icon: const Icon(Icons.checklist_rounded),
              onPressed: () => openSelection(context, id),
            ),
          IconButton(
            tooltip: 'Invite collaborators',
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () => context.push(
              '/invite?name=${Uri.encodeQueryComponent(playlist.name)}',
            ),
          ),
          if (!empty)
            IconButton(
              tooltip: 'Find in playlist',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => context.push('/library/playlist/$id/find'),
            ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint, SidewaveColors.canvas],
            stops: const [0, .68],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (empty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox.square(
                    dimension: 88,
                    child: PlaylistCover(playlistId: id, releases: const []),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: title),
                ],
              )
            else ...[
              LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: SizedBox.square(
                    dimension: (constraints.maxWidth * .72)
                        .clamp(0, 232)
                        .toDouble(),
                    child: PlaylistCover(playlistId: id, releases: releases),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              title,
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (smart)
                        TextButton.icon(
                          onPressed: () =>
                              editRule(context, ref, playlist: playlist),
                          icon: const Icon(Icons.auto_awesome_rounded),
                          label: const Text('Edit rule'),
                        )
                      else if (empty)
                        FilledButton.icon(
                          onPressed: addSamples,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add samples'),
                        )
                      else
                        TextButton.icon(
                          onPressed: addSamples,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add samples'),
                        ),
                      IconButton(
                        tooltip: 'Playlist options',
                        icon: const Icon(Icons.more_horiz_rounded),
                        onPressed: openOptions,
                      ),
                    ],
                  ),
                ),
                if (lead != null)
                  IconButton.filled(
                    tooltip: playing ? 'Pause sample' : 'Play sample',
                    onPressed: loading ? null : () => play(lead),
                    icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 30,
                    ),
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(52),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (empty)
              Text(
                smart
                    ? 'No matches yet. This playlist updates as you listen.'
                    : 'Add releases to start listening.',
                style: const TextStyle(color: SidewaveColors.muted),
              )
            else
              for (final release in releases)
                _PlaylistTrack(
                  release: release,
                  status: selected && active?.release.id == release.id
                      ? active?.status
                      : null,
                  onPlay: () => play(release),
                  onOptions: () => openTrackOptions(release),
                ),
          ],
        ),
      ),
    );
  }
}

enum _PlaylistAction { edit, rename, delete }

class _PlaylistTrack extends StatelessWidget {
  const _PlaylistTrack({
    required this.release,
    required this.status,
    required this.onPlay,
    required this.onOptions,
  });

  final Release release;
  final PreviewStatus? status;
  final VoidCallback onPlay;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    final playing = status == PreviewStatus.playing;
    final action = playing ? 'Pause' : 'Play';
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: '$action ${release.title}',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              horizontalTitleGap: 12,
              leading: SizedBox.square(
                dimension: 44,
                child: RecordArt(
                  track: release.id,
                  color: release.color,
                  radius: 8,
                ),
              ),
              title: Text(
                release.title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: playing
                      ? SidewaveColors.highlight
                      : SidewaveColors.text,
                ),
              ),
              subtitle: Text(
                release.artist,
                style: const TextStyle(color: SidewaveColors.muted),
              ),
              onTap: status == PreviewStatus.loading ? null : onPlay,
              trailing: playing
                  ? const Icon(
                      Icons.equalizer_rounded,
                      color: SidewaveColors.highlight,
                      size: 18,
                    )
                  : null,
            ),
          ),
        ),
        IconButton(
          tooltip: '${release.title} options',
          icon: const Icon(Icons.more_horiz_rounded),
          onPressed: onOptions,
        ),
      ],
    );
  }
}

Future<T?> _showActions<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label, IconData icon})> actions,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    top: false,
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final action in actions)
          ListTile(
            leading: Icon(action.icon),
            title: Text(action.label),
            onTap: () => Navigator.of(context).pop(action.value),
          ),
      ],
    ),
  ),
);

Future<String?> promptPlaylistName(
  BuildContext context, {
  String? currentName,
  bool folder = false,
}) {
  final key = GlobalKey<FormState>();
  var name = currentName ?? '';
  final action = currentName == null ? 'Create' : 'Save';
  return showDialog<String>(
    context: context,
    builder: (context) {
      void submit() {
        if (key.currentState!.validate()) {
          Navigator.of(context).pop(name.trim());
        }
      }

      return AlertDialog(
        scrollable: true,
        title: Text(
          '${currentName == null ? 'New' : 'Rename'} ${folder ? 'folder' : 'playlist'}',
        ),
        content: Form(
          key: key,
          child: TextFormField(
            initialValue: name,
            autofocus: true,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: folder ? 'Folder name' : 'Playlist name',
            ),
            onChanged: (value) => name = value,
            onFieldSubmitted: (_) => submit(),
            validator: (value) {
              final title = (value ?? '').trim();
              if (title.isEmpty) {
                return folder
                    ? 'Enter a folder name.'
                    : 'Enter a playlist name.';
              }
              if (title.length > maxPlaylistNameLength) {
                return 'Use $maxPlaylistNameLength characters or fewer.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: submit, child: Text(action)),
        ],
      );
    },
  );
}

Future<bool> _confirmDelete(BuildContext context, String name) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Delete playlist?'),
          content: Text('“$name” will be removed from your Library.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                'Delete',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      ) ??
      false;
}

class _SamplePicker extends ConsumerStatefulWidget {
  const _SamplePicker({required this.existing, required this.saved});
  final Set<String> saved;

  final List<String> existing;

  @override
  ConsumerState<_SamplePicker> createState() => _SamplePickerState();
}

class _SamplePickerState extends ConsumerState<_SamplePicker> {
  final _selected = <String>{};
  String query = '';
  String scope = 'All samples';

  @override
  Widget build(BuildContext context) {
    final choices = ref
        .watch(musicProvider)
        .tracks
        .where((release) => !widget.existing.contains(release.id))
        .toList();

    final matches = choices
        .where(
          (release) =>
              (scope == 'All samples' ||
                  (scope == 'Saved' ? widget.saved : _selected).contains(
                    release.id,
                  )) &&
              searchKey('${release.title} ${release.artist} ${release.genre}')
                  .contains(query),
        )
        .toList();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: keyboard > 0 ? 1 : .86,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Add samples',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close sample picker',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    if (choices.isEmpty)
                      const Text(
                        'All available samples are already in this playlist.',
                      )
                    else ...[
                      FilterField(
                        hint: 'Search samples',
                        onChanged: (text) => setState(() => query = text),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final option in [
                              'All samples',
                              'Saved',
                              'Selected',
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  selected: option == scope,
                                  label: Text(option),
                                  onSelected: (_) =>
                                      setState(() => scope = option),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (matches.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Text(
                            query.isNotEmpty
                                ? 'No samples match your search.'
                                : scope == 'Saved'
                                ? 'No more saved releases to add.'
                                : 'No samples selected.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: SidewaveColors.muted),
                          ),
                        ),
                      for (final release in matches)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: SizedBox.square(
                            dimension: 42,
                            child: RecordArt(
                              track: release.id,
                              color: release.color,
                              radius: 9,
                            ),
                          ),
                          title: Text(
                            release.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            release.artist,
                            style: const TextStyle(color: SidewaveColors.muted),
                          ),
                          value: _selected.contains(release.id),
                          onChanged: (checked) => setState(() {
                            if (checked == true) {
                              _selected.add(release.id);
                            } else {
                              _selected.remove(release.id);
                            }
                          }),
                        ),
                    ],
                  ],
                ),
              ),
              if (choices.isNotEmpty && keyboard == 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _selected.isEmpty
                          ? null
                          : () => Navigator.pop(context, _selected.toList()),
                      child: Text(
                        _selected.isEmpty
                            ? 'Add selected'
                            : 'Add ${playlistSampleCount(_selected.length)}',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
