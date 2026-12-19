import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';

typedef ListeningEntry = ({String releaseId, DateTime playedAt});

final listeningHistoryProvider =
    NotifierProvider<ListeningHistory, List<ListeningEntry>>(
      ListeningHistory.new,
    );

class ListeningHistory extends Notifier<List<ListeningEntry>> {
  static const _key = 'sidewave.history.v1';

  @override
  List<ListeningEntry> build() {
    final stored = ref.read(localStoreProvider).read(_key);
    if (stored is! List) return const [];
    final entries = <ListeningEntry>[];
    for (final item in stored.whereType<Map>()) {
      final id = item['releaseId'];
      final timestamp = item['playedAt'];
      final playedAt = timestamp is String
          ? DateTime.tryParse(timestamp)
          : null;
      if (id is String && playedAt != null) {
        entries.add((releaseId: id, playedAt: playedAt.toLocal()));
      }
    }
    return List.unmodifiable(entries);
  }

  void record(String releaseId) {
    ref.read(playLogProvider.notifier).add(releaseId);
    state = List.unmodifiable(
      [
        (releaseId: releaseId, playedAt: DateTime.now()),
        for (final entry in state)
          if (entry.releaseId != releaseId) entry,
      ].take(100),
    );
    ref.read(localStoreProvider).write(_key, [
      for (final entry in state)
        {
          'releaseId': entry.releaseId,
          'playedAt': entry.playedAt.toUtc().toIso8601String(),
        },
    ]);
  }
}

/// Separate from Recently played, which deliberately deduplicates releases.
final playLogProvider = NotifierProvider<PlayLog, List<ListeningEntry>>(
  PlayLog.new,
);

class PlayLog extends Notifier<List<ListeningEntry>> {
  static const key = 'sidewave.plays.v1';
  @override
  List<ListeningEntry> build() {
    final raw = ref.read(localStoreProvider).read(key);
    if (raw is! List) return const [];
    return List.unmodifiable([
      for (final row in raw.whereType<Map>().take(200))
        if (row['releaseId'] is String && row['playedAt'] is String)
          if (DateTime.tryParse(row['playedAt']) case final DateTime at)
            (releaseId: row['releaseId'] as String, playedAt: at.toLocal()),
    ]);
  }

  void add(String id) {
    state = List.unmodifiable([
      (releaseId: id, playedAt: DateTime.now()),
      ...state.take(199),
    ]);
    ref.read(localStoreProvider).write(key, [
      for (final e in state)
        {
          'releaseId': e.releaseId,
          'playedAt': e.playedAt.toUtc().toIso8601String(),
        },
    ]);
  }
}

class PlaySummary {
  final List<int> daily = List.filled(7, 0);
  final Map<String, int> counts = {};
  int get total => counts.values.fold(0, (a, b) => a + b);
  PlaySummary(
    Iterable<ListeningEntry> entries,
    DateTime now, {
    bool week = true,
  }) {
    DateTime day(DateTime t) => DateTime.utc(t.year, t.month, t.day);
    for (final e in entries) {
      final diff = day(now).difference(day(e.playedAt)).inDays;
      if (diff < 0 || week && diff >= 7) continue;
      if (diff < 7) daily[6 - diff]++;
      counts[e.releaseId] = (counts[e.releaseId] ?? 0) + 1;
    }
  }
}
