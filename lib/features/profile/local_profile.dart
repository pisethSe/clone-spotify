import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';

typedef LocalProfile = ({
  String displayName,
  bool onboarded,
  bool reduceMotion,
});

final localProfileProvider = NotifierProvider<ProfileController, LocalProfile>(
  ProfileController.new,
);

class ProfileController extends Notifier<LocalProfile> {
  static const _key = 'sidewave.profile.v1';

  @override
  LocalProfile build() {
    final stored = ref.read(localStoreProvider).read(_key);
    final values = stored is Map<String, dynamic>
        ? stored
        : const <String, dynamic>{};
    final name = values['displayName'];
    return (
      displayName: name is String ? name : '',
      onboarded: values['onboarded'] == true,
      reduceMotion: values['reduceMotion'] == true,
    );
  }

  void update({String? displayName, bool? onboarded, bool? reduceMotion}) {
    state = (
      displayName: displayName?.trim() ?? state.displayName,
      onboarded: onboarded ?? state.onboarded,
      reduceMotion: reduceMotion ?? state.reduceMotion,
    );
    ref.read(localStoreProvider).write(_key, {
      'displayName': state.displayName,
      'onboarded': state.onboarded,
      'reduceMotion': state.reduceMotion,
    });
  }
}
