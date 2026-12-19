import 'dart:collection';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';

enum QueueRepeat { off, all, one }

/// List semantics keep the editor, system transport and mini player on the
/// same immutable snapshot. A playlist is deliberately a subset of the catalog.
class PlaybackQueue extends UnmodifiableListView<Release> {
  PlaybackQueue(
    Iterable<Release> tracks, {
    this.source = 'catalog',
    this.title = 'All samples',
    this.repeat = QueueRepeat.off,
    Iterable<Release>? original,
  }) : original = original == null ? null : List.unmodifiable(original),
       super(List<Release>.of(tracks));

  final String source;
  final String title;
  final QueueRepeat repeat;
  final List<Release>? original;
  bool get shuffled => original != null;
  int indexOfId(String? id) => indexWhere((r) => r.id == id);

  /// Repeat one only affects automatic completion. A deliberate skip must
  /// still move the listener to the adjacent sample.
  Release? destination(String? id, int delta, {bool automatic = false}) {
    final index = indexOfId(id);
    if (index < 0) return null;
    if (automatic && repeat == QueueRepeat.one) return this[index];
    final next = index + delta;
    if (next >= 0 && next < length) return this[next];
    if (repeat == QueueRepeat.all && (automatic || length > 1)) {
      return this[next % length];
    }
    return null;
  }
}

final previewQueueOrderProvider =
    NotifierProvider<PreviewQueueOrder, PlaybackQueue>(PreviewQueueOrder.new);

class PreviewQueueOrder extends Notifier<PlaybackQueue> {
  static const _key = 'sidewave.queueOrder.v1';
  static const _settings = 'sidewave.queueSettings.v1';
  static const maxItems = 500;

  @override
  PlaybackQueue build() {
    final tracks = ref.watch(musicProvider).tracks.take(maxItems);
    final store = ref.read(localStoreProvider);
    final ids = store.read(_key);
    final raw = store.read(_settings);
    final data = raw is Map ? raw : const {};
    final repeat =
        QueueRepeat.values
            .where((mode) => mode.name == data['repeat'])
            .firstOrNull ??
        QueueRepeat.off;
    final source = data['source'] is String
        ? data['source'] as String
        : 'catalog';
    final title = data['title'] is String
        ? data['title'] as String
        : 'All samples';
    final byId = {for (final r in tracks) r.id: r};
    List<Release> resolve(List ids) {
      final remaining = Map.of(byId);
      return [
        for (final id in ids.whereType<String>()) ?remaining.remove(id),
        if (source == 'catalog') ...remaining.values,
      ];
    }

    final order = resolve(ids is List ? ids : const []);
    if (order.isEmpty) return PlaybackQueue(tracks, repeat: repeat);
    final original = data['original'] is List
        ? resolve(data['original'] as List)
        : null;
    final valid =
        original != null &&
        original.length == order.length &&
        order.length > 1 &&
        order.toSet().containsAll(original);
    return PlaybackQueue(
      order,
      source: source,
      title: title,
      repeat: repeat,
      original: valid ? original : null,
    );
  }

  void _commit(PlaybackQueue queue) {
    final store = ref.read(localStoreProvider);
    store.write(_key, [for (final track in queue) track.id]);
    store.write(_settings, {
      'source': queue.source,
      'title': queue.title,
      'repeat': queue.repeat.name,
      if (queue.original != null)
        'original': [for (final track in queue.original!) track.id],
    });
    state = queue;
  }

  void restore(PlaybackQueue previous) => _commit(previous);

  void useCatalog() {
    _commit(
      PlaybackQueue(
        ref.read(musicProvider).tracks.take(maxItems),
        repeat: state.repeat,
      ),
    );
  }

  void select(
    List<Release> tracks, {
    required String source,
    required String title,
  }) {
    final unique = {for (final r in tracks) r.id: r}.values.take(maxItems);
    if (unique.isEmpty) return;
    _commit(
      PlaybackQueue(unique, source: source, title: title, repeat: state.repeat),
    );
  }

  /// Draw from a different artist whenever possible. Keep the source order
  /// for the Now Playing shuffle toggle and skip a repeat on a fresh draw.
  Release? shufflePicks(
    List<Release> songs, {
    Release? current,
    Random? random,
  }) {
    final original = {for (final song in songs) song.id: song}.values
        .take(maxItems)
        .toList();
    if (original.isEmpty) return null;
    final pool = original.toList()..shuffle(random);
    final order = <Release>[];
    var last = current;
    while (pool.isNotEmpty) {
      var next = pool.indexWhere((song) => song.artist != last?.artist);
      if (next < 0) next = pool.indexWhere((song) => song.id != last?.id);
      last = pool.removeAt(next < 0 ? 0 : next);
      order.add(last);
    }
    _commit(
      PlaybackQueue(
        order,
        source: 'mix:rotation',
        title: 'On rotation',
        original: order.length > 1 ? original : null,
        repeat: QueueRepeat.off,
      ),
    );
    return order.first;
  }

  /// Explicit reordering becomes the new normal order.
  void save(List<Release> order) {
    if (order.length != state.length || !order.toSet().containsAll(state)) {
      return;
    }
    select(order, source: state.source, title: state.title);
  }

  /// SliverReorderableList supplies a destination after removing the source.
  /// A delayed drop must never move a different song after the queue changes.
  bool moveUpcoming(PlaybackQueue expected, String? current, int from, int to) {
    if (!identical(state, expected) || from == to || from < 0 || to < 0) {
      return false;
    }
    final active = state.indexOfId(current);
    if (current != null && active < 0) return false;
    final first = active + 1;
    if (from + first >= state.length || to + first >= state.length) {
      return false;
    }
    final order = state.toList();
    final track = order.removeAt(first + from);
    order.insert(first + to, track);
    save(order);
    return true;
  }

  void setRepeat(QueueRepeat mode) {
    if (mode == state.repeat || state.isEmpty) return;
    _commit(
      PlaybackQueue(
        state,
        source: state.source,
        title: state.title,
        repeat: mode,
        original: state.original,
      ),
    );
  }

  void setShuffle(bool enabled, String? current, {Random? random}) {
    if (enabled == state.shuffled || state.length < 2) return;
    if (!enabled) {
      _commit(
        PlaybackQueue(
          state.original!,
          source: state.source,
          title: state.title,
          repeat: state.repeat,
        ),
      );
      return;
    }
    final index = state.indexOfId(current);
    final rest = state.where((r) => r.id != current).toList();
    final previous = rest.first;
    rest.shuffle(random);
    if (rest.length > 1 && rest.first == previous) {
      rest.add(rest.removeAt(0));
    }
    _commit(
      PlaybackQueue(
        [if (index >= 0) state[index], ...rest],
        source: state.source,
        title: state.title,
        repeat: state.repeat,
        original: state,
      ),
    );
  }

  /// An ID can occur once in a Sidewave queue. Move an existing entry instead
  /// of duplicating it, including in the order used to switch shuffle off.
  bool enqueue(Release track, {required String? current, required bool next}) {
    if (track.id == current) return false;
    List<Release> inserted(List<Release> from) {
      final entries = from.where((r) => r.id != track.id).toList();
      final index = next
          ? entries.indexWhere((r) => r.id == current) + 1
          : entries.length;
      entries.insert(index, track);
      return entries;
    }

    final fresh = current == null && state.source == 'catalog';
    final order = inserted(fresh ? [] : state);
    if (order.length > maxItems) return false;
    _commit(
      PlaybackQueue(
        order,
        source: 'manual',
        title: 'Your queue',
        repeat: state.repeat,
        original: !fresh && state.shuffled ? inserted(state.original!) : null,
      ),
    );
    return true;
  }

  bool remove(String id, {required String? current}) {
    if (state.length < 2 || id == current || state.indexOfId(id) == -1) {
      return false;
    }
    _commit(
      PlaybackQueue(
        state.where((r) => r.id != id),
        source: 'manual',
        title: 'Your queue',
        repeat: state.repeat,
        original: state.length > 2
            ? state.original?.where((r) => r.id != id)
            : null,
      ),
    );
    return true;
  }
}
