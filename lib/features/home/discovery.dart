import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../onboarding/listening_preferences.dart';
import '../player/listening_history.dart';

typedef DailySnapshot = ({String day, List<String> ids});

class Discovery {
  const Discovery(this.day, this.home, this.recent, this.daily, this.reasons);
  final String day;
  final List<Release> home, recent, daily;
  final Map<String, String> reasons;

  // A changed track list must not take over the controls of a running mix.
  String get source {
    var hash = 0;
    for (final c in daily.map((r) => r.id).join('|').codeUnits) {
      hash = (hash * 31 + c) & 0x7fffffff;
    }
    return 'mix:daily-$day-$hash';
  }
}

Discovery recommend({
  required DateTime date,
  required List<Release> tracks,
  required List<ListeningEntry> history,
  required Set<String> saved,
  required Set<String> artists,
  required Set<String> hidden,
  DailySnapshot? snapshot,
}) {
  final calendar = DateTime.utc(date.year, date.month, date.day);
  final day = calendar.toIso8601String().substring(0, 10);
  final byId = {for (final r in tracks) r.id: r};
  final recent = <Release>[
    for (final id in history.map((h) => h.releaseId).toSet()) ?byId[id],
  ];
  final available = {...byId}..removeWhere((id, _) => hidden.contains(id));
  final heard = {for (final (i, r) in recent.indexed) r.id: i};
  final familiarGenres = <String>{
    for (final r in available.values)
      if (saved.contains(r.id) ||
          artists.contains(r.artist) ||
          (heard[r.id] ?? 100) < 5)
        r.genre,
  };
  final reasons = <String, String>{};
  final score = <String, int>{};
  final position = <String, int>{};
  for (final (index, r) in available.values.indexed) {
    position[r.id] = index;
    final rank = heard[r.id];
    final follows = artists.contains(r.artist);
    final likes = saved.contains(r.id);
    final similar = familiarGenres.contains(r.genre);
    score[r.id] =
        (follows ? 50 : 0) +
        (likes ? 40 : 0) +
        (rank == null ? 0 : 32 - (rank * 3).clamp(0, 30)) +
        (similar ? 6 : 0);
    reasons[r.id] = follows
        ? 'You follow this artist'
        : likes
        ? 'In your library'
        : rank != null
        ? 'Played recently'
        : similar
        ? 'More ${r.genre} for you'
        : 'New for you';
  }
  final home = available.values.toList()
    ..sort((a, b) {
      final byScore = score[b.id]!.compareTo(score[a.id]!);
      return byScore != 0
          ? byScore
          : position[a.id]!.compareTo(position[b.id]!);
    });
  // Rotate candidates by local calendar day, even over DST transitions.
  List<Release> rotate(Iterable<Release> items) {
    final list = items.toList();
    if (list.isEmpty) return list;
    final start = calendar.difference(DateTime.utc(1970)).inDays % list.length;
    return [...list.skip(start), ...list.take(start)];
  }

  bool familiar(Release r) =>
      heard.containsKey(r.id) ||
      saved.contains(r.id) ||
      artists.contains(r.artist);
  final known = home.where(familiar).toList();
  final fresh = home.where((r) => !familiar(r));
  final discoveries = [
    ...rotate(fresh.where((r) => familiarGenres.contains(r.genre))),
    ...rotate(fresh.where((r) => !familiarGenres.contains(r.genre))),
  ];
  final staples = [if (known.isNotEmpty) known.first, ...rotate(known.skip(1))];
  final ids = <String>{
    if (snapshot != null && snapshot.day == day)
      ...snapshot.ids.where(available.containsKey),
    for (var i = 0; i < staples.length || i < discoveries.length; i++) ...[
      if (i < staples.length) staples[i].id,
      if (i < discoveries.length) discoveries[i].id,
    ],
  };
  return Discovery(day, home, recent, [
    for (final id in ids.take(6)) available[id]!,
  ], reasons);
}

final localDayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(tomorrow.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return now;
});

final hiddenRecommendationsProvider =
    NotifierProvider<HiddenRecommendations, Set<String>>(
      HiddenRecommendations.new,
    );

class HiddenRecommendations extends Notifier<Set<String>> {
  static const _key = 'sidewave.hidden.v1';
  @override
  Set<String> build() {
    final data = ref.watch(localStoreProvider).read(_key);
    return data is List ? Set.unmodifiable(data.whereType<String>()) : const {};
  }

  void hide(String id) {
    final updated = {...state, id};
    if (updated.length > 500) updated.remove(updated.first);
    _save(updated);
  }

  void restore(String id) {
    if (ref.mounted) _save({...state}..remove(id));
  }

  void restoreAll() => _save({});
  void _save(Set<String> ids) {
    state = Set.unmodifiable(ids);
    ref.read(localStoreProvider).write(_key, ids.toList());
  }
}

final dailySnapshotProvider = NotifierProvider<DailySelection, DailySnapshot?>(
  DailySelection.new,
);

class DailySelection extends Notifier<DailySnapshot?> {
  static const _key = 'sidewave.daily.v1';
  @override
  DailySnapshot? build() {
    final raw = ref.watch(localStoreProvider).read(_key);
    if (raw case {'day': final String day, 'ids': final List ids}) {
      return (day: day, ids: ids.whereType<String>().take(6).toList());
    }
    return null;
  }

  // Freeze the order when the listener first opens or starts this mix.
  // Playback updates history, which is still free to reorder Home.
  void pin(Discovery mix) {
    final ids = mix.daily.map((r) => r.id).toList();
    if (ids.isEmpty ||
        (state?.day == mix.day && state?.ids.join('|') == ids.join('|'))) {
      return;
    }
    state = (day: mix.day, ids: ids);
    ref.read(localStoreProvider).write(_key, {'day': mix.day, 'ids': ids});
  }
}

final discoveryProvider = Provider<Discovery>(
  (ref) => recommend(
    date: ref.watch(localDayProvider),
    tracks: ref.watch(musicProvider).tracks,
    history: ref.watch(listeningHistoryProvider),
    artists: ref.watch(listeningPreferencesProvider).artists,
    saved: ref.watch(savedReleasesProvider),
    hidden: ref.watch(hiddenRecommendationsProvider),
    snapshot: ref.watch(dailySnapshotProvider),
  ),
);
