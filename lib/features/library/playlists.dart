import '../catalog/music_catalog.dart';
import 'organizer.dart';

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/catalog.dart';

typedef Playlist = ({String id, String name, List<String> releaseIds});

const maxPlaylists = 100;
const maxPlaylistNameLength = 60;

final playlistsProvider = NotifierProvider<PlaylistsController, List<Playlist>>(
  PlaylistsController.new,
);

List<Release> playlistReleases(
  Playlist playlist, [
  List<Release> source = catalog,
]) => [
  for (final id in playlist.releaseIds)
    ?source.where((release) => release.id == id).firstOrNull,
];

/// Project smart rules without writing derived tracks to storage.
final libraryPlaylistsProvider = Provider<List<Playlist>>((ref) {
  final base = ref.watch(playlistsProvider);
  final org = ref.watch(organizerProvider);
  final index = {for (final (i, p) in base.indexed) p.id: i};
  final lists = base.map((p) {
    final rule = org[p.id].rule;
    if (rule == null) return p;
    return (
      id: p.id,
      name: p.name,
      releaseIds: ref.watch(ruleMatchesProvider(rule)),
    );
  }).toList();
  lists.sort((a, b) {
    if (org[a.id].pinned != org[b.id].pinned) return org[a.id].pinned ? -1 : 1;
    final result = switch (org.sort) {
      PlaylistSort.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      PlaylistSort.size => b.releaseIds.length.compareTo(a.releaseIds.length),
      PlaylistSort.newest => 0,
    };
    return result != 0 ? result : index[a.id]!.compareTo(index[b.id]!);
  });
  return List.unmodifiable(lists);
});

class PlaylistsController extends Notifier<List<Playlist>> {
  static const _storageKey = 'sidewave.playlists.v1';

  @override
  List<Playlist> build() {
    final stored = ref.read(localStoreProvider).read(_storageKey);
    if (stored is! List) return const [];
    final playlists = <Playlist>[];
    for (final item in stored.whereType<Map<String, dynamic>>()) {
      final id = item['id'];
      final name = item['name'];
      final releaseIds = item['releaseIds'];
      if (id is! String ||
          !RegExp(r'^[a-z0-9-]{1,60}$').hasMatch(id) ||
          name is! String ||
          name.trim().isEmpty ||
          name.length > maxPlaylistNameLength ||
          releaseIds is! List ||
          playlists.any((playlist) => playlist.id == id)) {
        continue;
      }
      playlists.add((
        id: id,
        name: name.trim(),
        releaseIds: List.unmodifiable(
          // A missing track can return in a later catalog snapshot.
          releaseIds
              .whereType<String>()
              .where((id) => id.isNotEmpty && id.length <= 120)
              .toSet()
              .take(100),
        ),
      ));
      if (playlists.length == maxPlaylists) break;
    }
    return List.unmodifiable(playlists);
  }

  String? create(String name) {
    final title = name.trim();
    if (title.isEmpty ||
        title.length > maxPlaylistNameLength ||
        state.length >= maxPlaylists) {
      return null;
    }
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final suffix = Random.secure().nextInt(1 << 30).toRadixString(36);
    final id = '$time-$suffix';
    _save([(id: id, name: title, releaseIds: const []), ...state]);
    return id;
  }

  void edit(String id, String name, List<Release> samples) {
    if (ref.read(organizerProvider)[id].rule != null) return;
    final title = name.trim();
    if (title.isEmpty || title.length > maxPlaylistNameLength) return;
    final available = ref.read(musicProvider).tracks.map((r) => r.id).toSet();
    _update(
      id,
      (playlist) => (
        id: id,
        name: title,
        releaseIds: List.unmodifiable({
          ...samples
              .map((sample) => sample.id)
              .where(playlist.releaseIds.contains),
          ...playlist.releaseIds.where((id) => !available.contains(id)),
        }),
      ),
    );
  }

  void rename(String id, String name) {
    final title = name.trim();
    if (title.isEmpty || title.length > maxPlaylistNameLength) return;
    _update(
      id,
      (playlist) =>
          (id: playlist.id, name: title, releaseIds: playlist.releaseIds),
    );
  }

  void addReleases(String id, Iterable<String> releaseIds) {
    if (ref.read(organizerProvider)[id].rule != null) return;
    final available = ref
        .read(musicProvider)
        .tracks
        .map((release) => release.id)
        .toSet();
    _update(
      id,
      (playlist) => (
        id: playlist.id,
        name: playlist.name,
        releaseIds: List.unmodifiable(
          {
            ...playlist.releaseIds,
            ...releaseIds.where(available.contains),
          }.take(100),
        ),
      ),
    );
  }

  void removeRelease(String id, String releaseId) {
    if (ref.read(organizerProvider)[id].rule != null) return;
    _update(
      id,
      (playlist) => (
        id: playlist.id,
        name: playlist.name,
        releaseIds: List.unmodifiable(
          playlist.releaseIds.where((id) => id != releaseId),
        ),
      ),
    );
  }

  /// Check the entire change before saving either side of a move.
  bool bulk(
    String source,
    Set<String> selected, {
    String? target,
    bool remove = false,
  }) {
    final org = ref.read(organizerProvider);
    final from = state.where((p) => p.id == source).firstOrNull;
    if (from == null ||
        selected.isEmpty ||
        target == source ||
        (!remove && target == null) ||
        (remove && org[source].rule != null)) {
      return false;
    }
    final available = ref.read(musicProvider).tracks.map((t) => t.id).toSet();
    final rule = org[source].rule;
    final sourceIds = rule == null
        ? from.releaseIds
        : ref.read(ruleMatchesProvider(rule));
    final ids = sourceIds.where(selected.contains);
    if (ids.length != selected.length || !ids.every(available.contains)) {
      return false;
    }
    final to = state.where((p) => p.id == target).firstOrNull;
    if (target != null && (to == null || org[target].rule != null)) {
      return false;
    }
    final merged = {...?to?.releaseIds, ...ids};
    if (merged.length > 100) return false;
    _save([
      for (final p in state)
        if (p.id == target)
          (
            id: p.id,
            name: p.name,
            releaseIds: List<String>.unmodifiable(merged),
          )
        else if (p.id == source && remove)
          (
            id: p.id,
            name: p.name,
            releaseIds: List<String>.unmodifiable(
              p.releaseIds.where((id) => !selected.contains(id)),
            ),
          )
        else
          p,
    ]);
    return true;
  }

  void delete(String id) {
    ref.read(organizerProvider.notifier).forget(id);
    _save(state.where((playlist) => playlist.id != id));
  }

  void _update(String id, Playlist Function(Playlist) update) {
    _save(
      state.map((playlist) => playlist.id == id ? update(playlist) : playlist),
    );
  }

  void _save(Iterable<Playlist> playlists) {
    state = List.unmodifiable(playlists);
    ref.read(localStoreProvider).write(_storageKey, [
      for (final playlist in state)
        {
          'id': playlist.id,
          'name': playlist.name,
          'releaseIds': playlist.releaseIds,
        },
    ]);
  }
}
