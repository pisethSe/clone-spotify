import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';

enum TransitionMode { standard, gapless, crossfade }

const presets = <String, List<int>>{
  'Flat': [0, 0, 0],
  'Bass boost': [5, 0, -1],
  'Acoustic': [2, -2, 3],
  'Vocal': [-2, 4, 1],
};
const bandLabels = ['Bass', 'Mids', 'Treble'];

class Sound {
  final TransitionMode mode;
  final int fade;
  final List<int> bands;
  const Sound({
    this.mode = TransitionMode.standard,
    this.fade = 1000,
    this.bands = const [0, 0, 0],
  });
  bool get processed =>
      mode != TransitionMode.standard || bands.any((b) => b != 0);
  Map<String, Object> json() => {
    'mode': mode.name,
    'fade': fade,
    'bands': bands,
  };
  factory Sound.decode(Object? data) {
    if (data is! Map) return const Sound();
    final mode = TransitionMode.values
        .where((m) => m.name == data['mode'])
        .firstOrNull;
    final fade = data['fade'], bands = data['bands'];
    if (mode == null ||
        fade is! int ||
        fade < 250 ||
        fade > 2000 ||
        bands is! List ||
        bands.length != 3 ||
        !bands.every((b) => b is int && b.abs() <= 6)) {
      return const Sound();
    }
    return Sound(mode: mode, fade: fade, bands: List<int>.unmodifiable(bands));
  }
}

final soundProvider = NotifierProvider<SoundController, Sound>(
  SoundController.new,
);

class SoundController extends Notifier<Sound> {
  static const key = 'sidewave.sound.v1';
  @override
  Sound build() => Sound.decode(ref.read(localStoreProvider).read(key));
  void change({TransitionMode? mode, int? fade, List<int>? bands}) {
    state = Sound(
      mode: mode ?? state.mode,
      fade: (fade ?? state.fade).clamp(250, 2000),
      bands: bands == null || bands.length != 3
          ? state.bands
          : List.unmodifiable(bands.map((b) => b.clamp(-6, 6))),
    );
    ref.read(localStoreProvider).write(key, state.json());
  }
}

/// Times come from decoded PCM frame counts. The incoming item becomes
/// current at the start of its overlap with the preceding item.
class MixSpan {
  final double start, length;
  const MixSpan(this.start, this.length);
  static List<MixSpan> parse(List<dynamic> raw) => [
    for (final r in raw)
      MixSpan((r[0] as num).toDouble(), (r[1] as num).toDouble()),
  ];
  static int indexAt(List<MixSpan> spans, double ms) =>
      spans.lastIndexWhere((span) => ms >= span.start);
}
