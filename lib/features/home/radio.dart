import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../onboarding/listening_preferences.dart';
import '../player/listening_history.dart';
import '../search/search_engine.dart';
import 'discovery.dart';

enum Balance {
  balanced('Balanced'),
  fresh('More discovery'),
  familiar('More familiar');

  const Balance(this.label);
  final String label;
}

enum Vote { more, less }

enum StationKind { weekly, song, artist, mood, genre, picks }

typedef WeeklyOrder = ({String week, List<String> ids});
DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime monday(DateTime date) =>
    _day(date).subtract(Duration(days: date.weekday - 1));
String weekKey(DateTime date) =>
    monday(date).toIso8601String().substring(0, 10);

class Taste {
  const Taste({
    this.balance = Balance.balanced,
    this.history = true,
    this.feedback = const {},
    this.weekly,
  });
  final Balance balance;
  final bool history;
  final Map<String, Vote> feedback;
  final WeeklyOrder? weekly;
  Map<String, Object?> toJson() => {
    'balance': balance.name,
    'history': history,
    'feedback': feedback.map((k, v) => MapEntry(k, v.name)),
    'weekly': weekly == null
        ? null
        : {'week': weekly!.week, 'ids': weekly!.ids},
  };
  factory Taste.read(Object? raw) {
    if (raw is! Map) return const Taste();
    final votes = <String, Vote>{};
    if (raw['feedback'] case final Map data) {
      for (final e in data.entries.take(100)) {
        final value = Vote.values.where((v) => v.name == e.value).firstOrNull;
        if (value != null && e.key is String) votes[e.key as String] = value;
      }
    }
    WeeklyOrder? pinned;
    if (raw['weekly'] case {'week': final String week, 'ids': final List ids}) {
      final valid = ids.whereType<String>().toSet().take(5).toList();
      if (valid.isNotEmpty) {
        pinned = (week: week, ids: List.unmodifiable(valid));
      }
    }
    return Taste(
      balance:
          Balance.values.where((b) => b.name == raw['balance']).firstOrNull ??
          Balance.balanced,
      history: raw['history'] != false,
      feedback: Map.unmodifiable(votes),
      weekly: pinned,
    );
  }
}

final tasteProvider = NotifierProvider<TasteController, Taste>(
  TasteController.new,
);

class TasteController extends Notifier<Taste> {
  static const key = 'sidewave.discovery.v1';
  @override
  Taste build() => Taste.read(ref.watch(localStoreProvider).read(key));
  void _write(Taste next) {
    state = next;
    ref.read(localStoreProvider).write(key, next.toJson());
  }

  // Explicit taste changes rebuild suggestions. Ordinary playback never rewrites a weekly mix.
  void adjust({Balance? balance, bool? history, Map<String, Vote>? feedback}) {
    _write(
      Taste(
        balance: balance ?? state.balance,
        history: history ?? state.history,
        feedback: Map.unmodifiable(feedback ?? state.feedback),
      ),
    );
  }

  void respond(String id, Vote? choice) {
    final next = {...state.feedback}..remove(id);
    if (choice != null) next[id] = choice;
    if (next.length > 100) next.remove(next.keys.first);
    adjust(feedback: next);
  }

  bool get isActive => ref.mounted;
  void reset() => _write(const Taste());
  void pin(Station station) {
    if (station.kind != StationKind.weekly || station.tracks.isEmpty) return;
    final ids = station.tracks.map((r) => r.id).toList();
    if (state.weekly?.week == station.week &&
        state.weekly?.ids.join('|') == ids.join('|')) {
      return;
    }
    _write(
      Taste(
        history: state.history,
        balance: state.balance,
        feedback: state.feedback,
        weekly: (week: station.week, ids: List.unmodifiable(ids)),
      ),
    );
  }
}

class Station {
  Station(this.kind, this.week, this.title, this.tracks, this.reasons);
  final StationKind kind;
  final String week, title;
  final List<Release> tracks;
  final Map<String, String> reasons;
  String get source {
    var hash = 0;
    for (final code in [
      kind.name,
      title,
      ...tracks.map((r) => r.id),
    ].join('|').codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return 'mix:radio-$hash';
  }
}

final radioProvider = Provider<RadioLibrary>(
  (ref) => RadioLibrary(
    date: ref.watch(localDayProvider),
    tracks: ref.watch(musicProvider).tracks,
    saved: ref.watch(savedReleasesProvider),
    artists: ref.watch(listeningPreferencesProvider).artists,
    hidden: ref.watch(hiddenRecommendationsProvider),
    taste: ref.watch(tasteProvider),
    plays: ref.watch(playLogProvider),
    history: ref.watch(listeningHistoryProvider),
  ),
);

/// All ranking happens on the listener's device. Mood overlap supplies a
/// relationship between styles even when each artist has a single sample.
class RadioLibrary {
  RadioLibrary({
    required this.date,
    required List<Release> tracks,
    this.taste = const Taste(),
    this.saved = const {},
    this.artists = const {},
    Set<String> hidden = const {},
    List<ListeningEntry> plays = const [],
    List<ListeningEntry> history = const [],
  }) {
    for (final r in tracks) {
      if (!hidden.contains(r.id)) byId[r.id] = r;
    }
    if (taste.history) {
      final seen = <String>{};
      // Recently played keeps the latest entry per song and timestamps it
      // separately from the play log. Only use it to fill missing songs.
      final logged = plays.map((p) => p.releaseId).toSet();
      for (final p in [
        ...plays,
        ...history.where((p) => !logged.contains(p.releaseId)),
      ]) {
        if (!byId.containsKey(p.releaseId)) continue;
        final days = _day(date).difference(_day(p.playedAt)).inDays;
        if (days < 0 ||
            days >= 28 ||
            !seen.add('${p.releaseId}/${p.playedAt.microsecondsSinceEpoch}')) {
          continue;
        }
        final weight = days < 7
            ? 8
            : days < 14
            ? 5
            : 2;
        recent[p.releaseId] = ((recent[p.releaseId] ?? 0) + weight).clamp(
          0,
          32,
        );
      }
    }
    for (final r in byId.values) {
      final vote = taste.feedback[r.id];
      final strength =
          (saved.contains(r.id) ? 12 : 0) +
          (artists.contains(r.artist) ? 10 : 0) +
          (recent[r.id] ?? 0);
      if (strength > 0) familiar.add(r.id);
      final signal = vote == Vote.less
          ? -36
          : vote == Vote.more
          ? 52
          : strength;
      if (signal != 0) signals[r] = signal;
    }
    final start = monday(date).difference(DateTime.utc(1970, 1, 5)).inDays ~/ 7;
    for (final (index, r) in byId.values.indexed) {
      final seen = familiar.contains(r.id);
      final direct = taste.feedback[r.id];
      var affinity = 0, best = 0;
      Release? neighbor;
      for (final entry in signals.entries) {
        if (entry.key.id == r.id) continue;
        final related = connection(entry.key, r) * entry.value ~/ 10;
        affinity += related;
        if (related > best) {
          neighbor = entry.key;
          best = related;
        }
      }
      final value =
          (recent[r.id] ?? 0) +
          (saved.contains(r.id) ? 14 : 0) +
          (artists.contains(r.artist) ? 12 : 0);
      final bias = switch (taste.balance) {
        Balance.fresh => seen ? -65 : 20,
        Balance.familiar => seen ? 38 : 0,
        Balance.balanced => 0,
      };
      score[r.id] =
          value +
          bias +
          affinity.clamp(-35, 40) +
          (direct == Vote.more
              ? 150
              : direct == Vote.less
              ? -180
              : 0);
      rotation[r.id] = (index - start) % byId.length;
      reasons[r.id] = direct == Vote.more
          ? 'You asked for more like this'
          : direct == Vote.less
          ? 'You asked for less like this'
          : taste.balance == Balance.fresh && !seen
          ? 'A new pick for your discovery setting'
          : recent.containsKey(r.id)
          ? 'In your last four weeks of listening'
          : saved.contains(r.id)
          ? 'You saved this song'
          : artists.contains(r.artist)
          ? 'You follow ${r.artist}'
          : neighbor != null
          ? 'Similar to ${neighbor.title}'
          : 'Explore ${r.genre}';
    }
    ranked = byId.values.toList()..sort((a, b) => compare(a, b, score));
  }
  final DateTime date;
  final Taste taste;
  final Set<String> saved, artists;
  final byId = <String, Release>{};
  final recent = <String, int>{},
      score = <String, int>{},
      rotation = <String, int>{};
  final reasons = <String, String>{};
  final signals = <Release, int>{};
  final familiar = <String>{};
  late final List<Release> ranked;
  String get week => weekKey(date);
  int compare(Release a, Release b, Map<String, int> scores) {
    final delta = scores[b.id]!.compareTo(scores[a.id]!);
    return delta != 0 ? delta : rotation[a.id]!.compareTo(rotation[b.id]!);
  }

  static int connection(Release seed, Release other) {
    if (seed.artist == other.artist) return 12;
    if (seed.genre == other.genre) return 10;
    return Mood.values
            .where(
              (m) =>
                  m.genres.contains(seed.genre) &&
                  m.genres.contains(other.genre),
            )
            .length *
        4;
  }

  List<Release> get suggestedArtists {
    final names = <String>{};
    return [
      for (final r in ranked)
        if (!artists.contains(r.artist) &&
            taste.feedback[r.id] != Vote.less &&
            names.add(r.artist))
          r,
    ];
  }

  List<Mood> get moods {
    final available = Mood.values
        .where((m) => ranked.any((r) => m.genres.contains(r.genre)))
        .toList();
    int strength(Mood mood) => signals.entries
        .where((e) => mood.genres.contains(e.key.genre))
        .fold(0, (n, e) => n + e.value);
    return available..sort((a, b) {
      final d = strength(b).compareTo(strength(a));
      return d == 0 ? a.index.compareTo(b.index) : d;
    });
  }

  List<String> get genres => ranked.map((r) => r.genre).toSet().toList();
  Station get weekly {
    final picked = <String>{};
    if (taste.weekly?.week == week) {
      picked.addAll(taste.weekly!.ids.where(byId.containsKey));
    }
    final pool = ranked
        .where((t) => taste.feedback[t.id] != Vote.less)
        .toList();
    final newSongs = pool.where((t) => !familiar.contains(t.id)).toList();
    // Reserve space for discoveries in the weekly set even on a plays-heavy account.
    final quota = switch (taste.balance) {
      Balance.fresh => 4,
      Balance.balanced => 2,
      Balance.familiar => 1,
    };
    final surprise = [...newSongs.length >= 2 ? newSongs : pool]
      ..sort((a, b) => rotation[a.id]!.compareTo(rotation[b.id]!));
    final candidates = <Release>{
      ...pool.where((r) => taste.feedback[r.id] == Vote.more),
      if (surprise.isNotEmpty) surprise.first,
      ...newSongs.take(quota),
      ...pool,
      ...ranked,
    };
    for (final r in candidates) {
      if (picked.length >= 5) break;
      picked.add(r.id);
    }
    final list = [for (final id in picked.take(5)) byId[id]!];
    return Station(StationKind.weekly, week, 'Discover Weekly', list, reasons);
  }

  Station build(StationKind kind, [String key = '', int variation = 0]) {
    if (kind == StationKind.weekly) return weekly;
    if (kind == StationKind.picks) {
      return Station(kind, week, 'Songs for you', ranked, reasons);
    }
    final seed = byId[key];
    final mood = Mood.values.where((m) => m.name == key).firstOrNull;
    final label = switch (kind) {
      StationKind.song => seed?.title,
      StationKind.artist => seed?.artist,
      StationKind.mood => mood?.label,
      StationKind.genre => genres.contains(key) ? key : null,
      _ => null,
    };
    if (label == null) return Station(kind, week, 'Unavailable', [], {});
    final mixScores = <String, int>{}, why = {...reasons};
    final options = ranked
        .where(
          (r) => kind != StationKind.mood || mood!.genres.contains(r.genre),
        )
        .toList();
    final base = kind == StationKind.genre
        ? options.firstWhere((r) => r.genre == key)
        : seed;
    for (final r in options) {
      var boost = 0;
      if (base != null) {
        if (r.id == base.id) {
          boost = 1000;
          why[r.id] = 'Station starting point';
        } else if (kind == StationKind.artist && r.artist == base.artist ||
            kind == StationKind.genre && r.genre == key) {
          boost = 400;
          why[r.id] = 'More $label';
        } else {
          final overlap = connection(base, r);
          boost = overlap * (kind == StationKind.artist ? 5 : 9);
          if (overlap > 0 && taste.feedback[r.id] == null) {
            why[r.id] = 'Similar to ${base.title}';
          }
        }
      }
      mixScores[r.id] = score[r.id]! + boost;
    }
    options.sort((a, b) => compare(a, b, mixScores));
    final anchor = base == null ? 0 : 1;
    final rest = options.skip(anchor).toList();
    final offset = rest.isEmpty ? 0 : variation % rest.length;
    final songs = [
      ...options.take(anchor),
      ...rest.skip(offset),
      ...rest.take(offset),
    ].take(6).toList();
    return Station(
      kind,
      week,
      kind == StationKind.mood ? '$label Mix' : '$label Radio',
      songs,
      why,
    );
  }
}
