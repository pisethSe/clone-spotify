import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import 'player_preferences.dart';

String audioOutputName(Iterable<AudioDevice> devices) {
  final names = devices
      .where((d) => d.isOutput)
      .map((d) => d.name.trim())
      .where((name) => name.isNotEmpty)
      .toSet();
  return names.isEmpty ? 'System audio output' : names.join(', ');
}

// Names stay in this view. Avoid putting device identifiers into preferences.
final audioOutputProvider = StreamProvider.autoDispose<String>((ref) async* {
  if (!nativeIOS) return;
  final session = await AudioSession.instance;
  yield audioOutputName(await session.getDevices(includeInputs: false));
  yield* session.devicesStream.map(audioOutputName).distinct();
});

class AudioOutput extends ConsumerWidget {
  const AudioOutput({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!nativeIOS) return const SizedBox.shrink();
    final route = ref.watch(audioOutputProvider);
    return Material(
      color: SidewaveColors.panel,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AirPlay & audio',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      route.asData?.value ?? 'Choose an audio output',
                      style: const TextStyle(color: SidewaveColors.muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox.square(
              dimension: 52,
              child: UiKitView(viewType: 'app.sidewave/audio-route'),
            ),
          ],
        ),
      ),
    );
  }
}
