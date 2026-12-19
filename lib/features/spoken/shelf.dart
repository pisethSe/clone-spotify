import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/local_store.dart';
import '../podcasts/podcast_catalog.dart';
import 'narration.dart';

const speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
String timeLabel(int ms) =>
    '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, "0")}';
String speedLabel(double speed) =>
    '${speed == speed.round() ? speed.round() : speed}×';

class Part {
  const Part(
    this.id,
    this.title,
    this.series,
    this.tint, {
    this.show,
    this.book,
    this.number,
  });
  final String id, title, series;
  final Color tint;
  final PodcastShow? show;
  final Book? book;
  final int? number;
  int get ms => narrationData[id]!['ms'] as int;
  String get sha => narrationData[id]!['sha'] as String;
  String get script => narrationData[id]!['script'] as String;
  String get asset => 'assets/spoken/$id.mp3';
  String get route => '/listen/$id';
  String get detail =>
      book != null ? 'Chapter $number · ${book!.title}' : series;
  Part? get next => book != null && number! < book!.parts.length
      ? book!.parts[number!]
      : null;
}

class Book {
  Book(Map<String, Object> data)
    : id = data['id'] as String,
      title = data['title'] as String,
      author = data['author'] as String,
      genre = data['genre'] as String {
    parts = [
      for (final (i, c) in (data['chapters'] as List).indexed)
        Part(c['id'], c['title'], title, tint, book: this, number: i + 1),
    ];
  }
  final String id, title, author, genre;
  late final List<Part> parts;
  Color get tint =>
      id == 'last-ferry' ? const Color(0xff94d5dc) : const Color(0xffecc089);
  int get ms => parts.fold(0, (sum, p) => sum + p.ms);
  Part resume(Shelf shelf) {
    for (final p in shelf.progress) {
      final i = parts.indexWhere((t) => t.id == p.id);
      if (i < 0) continue;
      if (!p.done) return parts[i];
      final next = parts.skip(i + 1).where((t) => !shelf.done(t)).firstOrNull;
      if (next != null) return next;
      break;
    }
    return parts.where((t) => !shelf.done(t)).firstOrNull ?? parts.first;
  }
}

final books = [for (final item in bookData) Book(item)];
final spokenParts = <String, Part>{
  for (final s in podcastCatalog)
    for (final e in s.episodes)
      e.id: Part(e.id, e.title, s.name, s.color, show: s),
  for (final b in books)
    for (final part in b.parts) part.id: part,
};

typedef Progress = ({String id, int ms, bool done});
typedef Mark = ({String id, int ms});

class Shelf {
  const Shelf({
    this.progress = const [],
    this.marks = const [],
    this.saved = const [],
    this.speed = 1.0,
  });
  final double speed;
  final List<Progress> progress;
  final List<Mark> marks;
  final List<String> saved;
  Progress? last(Part t) => progress.where((x) => x.id == t.id).firstOrNull;
  bool done(Part t) => last(t)?.done ?? false;
  int resume(Part t) => done(t) ? 0 : (last(t)?.ms ?? 0);
  int percent(Book b) =>
      (100 * b.parts.fold(0, (n, t) => n + (done(t) ? t.ms : resume(t))) / b.ms)
          .round();
  List<Part> get ongoing {
    final result = <String, Part>{};
    for (final p in progress) {
      final t = spokenParts[p.id];
      if (t == null) continue;
      final book = t.book;
      if (book != null) {
        if (!book.parts.every(done)) {
          result.putIfAbsent(book.id, () => book.resume(this));
        }
      } else if (!p.done && p.ms > 0) {
        result[p.id] = t;
      }
    }
    return result.values.toList();
  }

  factory Shelf.read(Object? data) {
    if (data is! Map) return const Shelf();
    Iterable<Map> entries(String key) =>
        data[key] is List ? (data[key] as List).whereType<Map>() : const [];
    int pos(Map v) => (v['ms'] as int).clamp(0, spokenParts[v['id']]!.ms - 1);
    bool valid(Map v) => spokenParts.containsKey(v['id']) && v['ms'] is int;
    final seen = <String>{};
    return Shelf(
      speed: speeds.where((s) => s == data['speed']).firstOrNull ?? 1,
      progress: [
        for (final v in entries('progress').where(valid))
          if (seen.add(v['id']))
            (id: v['id'] as String, ms: pos(v), done: v['done'] == true),
      ],
      marks: {
        for (final v in entries('marks').where(valid).take(100))
          (id: v['id'] as String, ms: pos(v)),
      }.toList(),
      saved: data['books'] is List
          ? (data['books'] as List)
                .whereType<String>()
                .toSet()
                .take(100)
                .toList()
          : [],
    );
  }
  Map<String, Object> get json => {
    'speed': speed,
    'books': saved,
    'progress': [
      for (final p in progress) {'id': p.id, 'ms': p.ms, 'done': p.done},
    ],
    'marks': [
      for (final m in marks) {'id': m.id, 'ms': m.ms},
    ],
  };
}

final shelfProvider = NotifierProvider<ShelfController, Shelf>(
  ShelfController.new,
);

class ShelfController extends Notifier<Shelf> {
  static const key = 'sidewave.spoken.v1';
  @override
  Shelf build() => Shelf.read(ref.watch(localStoreProvider).read(key));
  void _save({
    List<Progress>? progress,
    List<Mark>? marks,
    List<String>? saved,
    double? speed,
  }) {
    state = Shelf(
      progress: progress ?? state.progress,
      marks: marks ?? state.marks,
      saved: saved ?? state.saved,
      speed: speed ?? state.speed,
    );
    ref.read(localStoreProvider).write(key, state.json);
  }

  void record(Part t, int ms, {bool done = false}) {
    final p = (id: t.id, ms: ms.clamp(0, t.ms - 1), done: done);
    if (state.progress.firstOrNull == p) return;
    _save(
      progress: [
        p,
        ...state.progress.where((e) => e.id != t.id),
      ].take(200).toList(),
    );
  }

  void setSpeed(double value) {
    if (speeds.contains(value)) _save(speed: value);
  }

  void toggleBook(Book book) => _save(
    saved: state.saved.contains(book.id)
        ? state.saved.where((id) => id != book.id).toList()
        : [book.id, ...state.saved].take(100).toList(),
  );
  void remove(Mark m) =>
      _save(marks: state.marks.where((v) => v != m).toList());
  bool mark(Part t, int ms) {
    final m = (id: t.id, ms: ms.clamp(0, t.ms - 1) ~/ 1000 * 1000);
    if (state.marks.contains(m) || state.marks.length >= 100) return false;
    _save(marks: [m, ...state.marks]);
    return true;
  }
}
