import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';

typedef Release = ({
  String id,
  String title,
  String artist,
  String genre,
  Color color,
});

const catalog = <Release>[
  (
    id: 'violet-skies',
    title: 'Violet Skies',
    artist: 'Nova Lane',
    genre: 'Dream pop',
    color: Color(0xFFD9BDFE),
  ),
  (
    id: 'the-long-way',
    title: 'The Long Way',
    artist: 'Orchard Vale',
    genre: 'Indie folk',
    color: Color(0xFFF4D498),
  ),
  (
    id: 'glass-hours',
    title: 'Glass Hours',
    artist: 'Violet Relay',
    genre: 'Electronic',
    color: Color(0xFFB8CEFF),
  ),
  (
    id: 'soft-tides',
    title: 'Soft Tides',
    artist: 'Maré Sol',
    genre: 'R&B',
    color: Color(0xFFD9E8A8),
  ),
  (
    id: 'night-service',
    title: 'Night Service',
    artist: 'Saint Static',
    genre: 'Hip-hop',
    color: Color(0xFFF0AFCB),
  ),
  (
    id: 'open-window',
    title: 'Open Window',
    artist: 'June Harbor',
    genre: 'Ambient',
    color: Color(0xFFACE1D5),
  ),
  (
    id: 'after-the-bridge',
    title: 'After the Bridge',
    artist: 'West of Arden',
    genre: 'Alt rock',
    color: Color(0xFFF5B4A3),
  ),
  (
    id: 'blue-hour',
    title: 'Blue Hour',
    artist: 'Olive Coast',
    genre: 'Jazz',
    color: Color(0xFFF2DE92),
  ),
];

final savedReleasesProvider =
    NotifierProvider<SavedReleasesController, Set<String>>(
      SavedReleasesController.new,
    );

class SavedReleasesController extends Notifier<Set<String>> {
  static const _key = 'sidewave.saved.v1';

  @override
  Set<String> build() {
    final stored = ref.read(localStoreProvider).read(_key);
    return stored is List
        ? Set.unmodifiable(stored.whereType<String>())
        : const {};
  }

  void toggle(String id) {
    final updated = {...state};
    if (!updated.remove(id)) updated.add(id);
    state = Set.unmodifiable(updated);
    ref.read(localStoreProvider).write(_key, state.toList());
  }
}
