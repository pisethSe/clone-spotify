import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../onboarding/listening_preferences.dart';
import '../player/listening_history.dart';

enum PlaylistSort {
  newest('Newest first'),
  name('Playlist name'),
  size('Most tracks');

  const PlaylistSort(this.label);
  final String label;
}

enum SmartRule {
  saved('Saved releases'),
  recent('Recently played'),
  followed('Artists you follow');

  const SmartRule(this.label);
  final String label;
}

class PlaylistStyle {
  final String? folder, cover;
  final SmartRule? rule;
  final bool pinned;
  const PlaylistStyle({
    this.folder,
    this.cover,
    this.rule,
    this.pinned = false,
  });
  Release? art(List<Release> tracks) =>
      tracks.where((t) => t.id == cover).firstOrNull;
  Map<String, dynamic> values() => {
    'folder': ?folder,
    'cover': ?cover,
    'rule': ?rule?.name,
    if (pinned) 'pinned': true,
  };
}

class Organization {
  final Map<String, String> folders;
  final Map<String, PlaylistStyle> items;
  final PlaylistSort sort;
  Organization(
    Map<String, String> folders,
    Map<String, PlaylistStyle> items,
    this.sort,
  ) : folders = Map.unmodifiable(folders),
      items = Map.unmodifiable(items);
  PlaylistStyle operator [](String id) => items[id] ?? const PlaylistStyle();
}

final organizerProvider = NotifierProvider<Organizer, Organization>(
  Organizer.new,
);

class Organizer extends Notifier<Organization> {
  static const key = 'sidewave.organizer.v1';
  static final validId = RegExp(r'^[a-z0-9-]{1,60}$');
  @override
  Organization build() {
    final raw = ref.read(localStoreProvider).read(key);
    final data = raw is Map ? raw : const {};
    final folders = <String, String>{};
    final items = <String, PlaylistStyle>{};
    Iterable<Map> rows(String key) =>
        data[key] is List ? (data[key] as List).whereType<Map>() : const [];
    for (final f in rows('folders').take(50)) {
      final id = f['id'], name = f['name'];
      if (id is String &&
          validId.hasMatch(id) &&
          name is String &&
          name.length <= 60 &&
          name.trim().isNotEmpty) {
        folders[id] = name.trim();
      }
    }
    for (final p in rows('items').take(100)) {
      final id = p['id'], cover = p['cover'];
      if (id is! String || !validId.hasMatch(id)) continue;
      items[id] = PlaylistStyle(
        folder: folders.containsKey(p['folder']) ? p['folder'] as String : null,
        pinned: p['pinned'] == true,
        rule: SmartRule.values.where((r) => r.name == p['rule']).firstOrNull,
        cover: cover is String && RegExp(r'^[a-z0-9-]{1,120}$').hasMatch(cover)
            ? cover
            : null,
      );
    }
    return Organization(
      folders,
      items,
      PlaylistSort.values.where((s) => s.name == data['sort']).firstOrNull ??
          PlaylistSort.newest,
    );
  }

  void _save({
    Map<String, String>? folders,
    Map<String, PlaylistStyle>? items,
    PlaylistSort? sort,
  }) {
    state = Organization(
      folders ?? state.folders,
      items ?? state.items,
      sort ?? state.sort,
    );
    ref.read(localStoreProvider).write(key, {
      'sort': state.sort.name,
      'folders': [
        for (final e in state.folders.entries) {'id': e.key, 'name': e.value},
      ],
      'items': [
        for (final e in state.items.entries)
          if (e.value.values().isNotEmpty) {'id': e.key, ...e.value.values()},
      ],
    });
  }

  void sort(PlaylistSort value) => _save(sort: value);
  String? saveFolder(String value, {String? id}) {
    final name = value.trim();
    if (name.isEmpty ||
        name.length > 60 ||
        (id == null
            ? state.folders.length >= 50
            : !state.folders.containsKey(id))) {
      return null;
    }
    final key = id ?? DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    _save(folders: {...state.folders, key: name});
    return key;
  }

  void removeFolder(String id) {
    _save(
      folders: {...state.folders}..remove(id),
      items: {
        for (final e in state.items.entries)
          e.key: e.value.folder == id
              ? PlaylistStyle(
                  cover: e.value.cover,
                  rule: e.value.rule,
                  pinned: e.value.pinned,
                )
              : e.value,
      },
    );
  }

  void forget(String id) {
    if (state.items.containsKey(id)) _save(items: {...state.items}..remove(id));
  }

  void _update(String id, PlaylistStyle value) =>
      _save(items: {...state.items, id: value});
  void pin(String id) {
    final p = state[id];
    _update(
      id,
      PlaylistStyle(
        folder: p.folder,
        cover: p.cover,
        rule: p.rule,
        pinned: !p.pinned,
      ),
    );
  }

  void move(String id, String? folder) {
    if (folder != null && !state.folders.containsKey(folder)) return;
    final p = state[id];
    _update(
      id,
      PlaylistStyle(
        folder: folder,
        cover: p.cover,
        rule: p.rule,
        pinned: p.pinned,
      ),
    );
  }

  void cover(String id, String? track) {
    if (track != null &&
        !ref.read(musicProvider).tracks.any((t) => t.id == track)) {
      return;
    }
    final p = state[id];
    _update(
      id,
      PlaylistStyle(
        folder: p.folder,
        cover: track,
        rule: p.rule,
        pinned: p.pinned,
      ),
    );
  }

  void rule(String id, SmartRule rule) {
    final p = state[id];
    _update(
      id,
      PlaylistStyle(
        folder: p.folder,
        cover: p.cover,
        rule: rule,
        pinned: p.pinned,
      ),
    );
  }
}

final ruleMatchesProvider = Provider.family<List<String>, SmartRule>((
  ref,
  rule,
) {
  final tracks = ref.watch(musicProvider).tracks;
  final available = tracks.map((t) => t.id).toSet();
  final ids = switch (rule) {
    SmartRule.saved => ref.watch(savedReleasesProvider).toList().reversed,
    SmartRule.recent =>
      ref.watch(listeningHistoryProvider).map((e) => e.releaseId),
    SmartRule.followed => _followed(
      tracks,
      ref.watch(listeningPreferencesProvider).artists,
    ),
  };
  return List.unmodifiable(ids.where(available.contains).toSet().take(100));
});
Iterable<String> _followed(List<Release> tracks, Iterable<String> artists) =>
    tracks.where((t) => artists.contains(t.artist)).map((t) => t.id);
