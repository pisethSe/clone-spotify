import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';

const musicSpeeds = <double>[.75, 1, 1.25, 1.5, 1.75, 2];

typedef PlayerPreferences = ({double speed, bool haptics, bool expandedQueue});

const playerPreferenceKey = 'sidewave.playerPrefs.v1';
const defaultPlayerPreferences = (
  speed: 1.0,
  haptics: true,
  expandedQueue: false,
);

PlayerPreferences decodePlayerPreferences(Object? raw) {
  if (raw is! Map) return defaultPlayerPreferences;
  return (
    speed: musicSpeeds.where((s) => s == raw['speed']).firstOrNull ?? 1.0,
    haptics: raw['haptics'] != false,
    expandedQueue: raw['expandedQueue'] == true,
  );
}

Map<String, Object> encodePlayerPreferences(PlayerPreferences value) => {
  'speed': value.speed,
  'haptics': value.haptics,
  'expandedQueue': value.expandedQueue,
};

final playerPreferencesProvider =
    NotifierProvider<PlayerPreferencesController, PlayerPreferences>(
      PlayerPreferencesController.new,
    );

class PlayerPreferencesController extends Notifier<PlayerPreferences> {
  @override
  PlayerPreferences build() => decodePlayerPreferences(
    ref.read(localStoreProvider).read(playerPreferenceKey),
  );

  void change({double? speed, bool? haptics, bool? expandedQueue}) {
    if (speed != null && !musicSpeeds.contains(speed)) return;
    final next = (
      speed: speed ?? state.speed,
      haptics: haptics ?? state.haptics,
      expandedQueue: expandedQueue ?? state.expandedQueue,
    );
    if (next == state) return;
    state = next;
    ref
        .read(localStoreProvider)
        .write(playerPreferenceKey, encodePlayerPreferences(next));
  }
}

bool get nativeIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

void playerFeedback(WidgetRef ref, {bool impact = false}) {
  if (!nativeIOS || !ref.read(playerPreferencesProvider).haptics) return;
  unawaited(
    impact ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick(),
  );
}
