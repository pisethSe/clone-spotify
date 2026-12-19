import 'dart:async';

import 'package:camera/camera.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../core/widgets/feature_page.dart';
import '../account/api.dart';
import '../player/preview_player.dart';
import 'clip_api.dart';
import 'clip_player.dart';
import 'take_native.dart' if (dart.library.js_interop) 'take_web.dart';

class RecorderPage extends ConsumerStatefulWidget {
  const RecorderPage(this.api, {super.key, this.video = false});
  final ClipApi api;
  final bool video;
  @override
  ConsumerState<RecorderPage> createState() => _RecorderPageState();
}

class _RecorderPageState extends ConsumerState<RecorderPage>
    with WidgetsBindingObserver {
  late bool video = widget.video;
  AudioRecorder? mic;
  CameraController? camera;
  int lens = 0, seconds = 0;
  bool recording = false, busy = false, captured = false;
  XFile? take;
  String? error;
  String nonce = const Uuid().v4();
  Timer? timer;
  StreamSubscription<Amplitude>? meter;
  final levels = List<double>.filled(49, .04);
  final elapsed = Stopwatch();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (recording && !busy) {
        unawaited(stop());
      } else if (camera != null && !busy) {
        unawaited(closeCamera());
      }
    }
  }

  Future<void> closeCamera() async {
    final c = camera;
    camera = null;
    if (mounted) setState(() {});
    await c?.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    unawaited(meter?.cancel());
    final recorder = mic;
    if (recorder != null) unawaited(shutDown(recorder));
    unawaited(camera?.dispose());
    if (take != null) unawaited(releaseTake(take!.path, captured));
    super.dispose();
  }

  Future<void> shutDown(AudioRecorder recorder) async {
    try {
      if (await recorder.isRecording()) await recorder.cancel();
    } finally {
      await recorder.dispose();
    }
  }

  Future<void> initCamera() async {
    await closeCamera();
    if (!mounted) return;
    final options = await availableCameras();
    if (!mounted) return;
    if (options.isEmpty) {
      throw const ApiFailure(
        400,
        'No camera found. You can choose a file instead.',
      );
    }
    final c = CameraController(
      options[lens % options.length],
      ResolutionPreset.medium,
      enableAudio: true,
    );
    try {
      await c.initialize();
    } catch (_) {
      await c.dispose();
      rethrow;
    }
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() => camera = c);
  }

  Future<void> run(Future<void> Function() job, {String? failure}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiFailure ? e.message : failure ?? clipError(e),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> start() => run(
    () async {
      await ref.read(previewPlayerProvider.notifier).pause();
      if (!mounted) return;
      if (video) {
        if (camera == null) {
          await initCamera();
          return;
        }
        await camera!.startVideoRecording();
      } else {
        final rec = mic ??= AudioRecorder();
        if (!await rec.hasPermission()) {
          throw const ApiFailure(
            403,
            'Microphone access is off. Enable it in settings or choose a file.',
          );
        }
        if (!mounted) return;
        final encoder =
            kIsWeb && await rec.isEncoderSupported(AudioEncoder.opus)
            ? AudioEncoder.opus
            : AudioEncoder.aacLc;
        if (!mounted) return;
        await rec.start(
          RecordConfig(encoder: encoder, numChannels: 1, sampleRate: 44100),
          path: await recordingPath(nonce),
        );
        if (!mounted) return;
        meter = rec.onAmplitudeChanged(const Duration(milliseconds: 95)).listen(
          (amp) {
            if (!mounted || !recording) return;
            setState(() {
              levels.setRange(0, levels.length - 1, levels, 1);
              levels.last = ((amp.current + 60) / 60).clamp(.04, 1.0);
            });
          },
          onError: (_) {},
        );
      }
      if (!mounted) return;
      elapsed
        ..reset()
        ..start();
      recording = true;
      seconds = 0;
      timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted) return;
        if (seconds != elapsed.elapsed.inSeconds) {
          setState(() => seconds = elapsed.elapsed.inSeconds);
        }
        if (seconds >= 90) unawaited(stop());
      });
    },
    failure: video
        ? 'Check camera and microphone access or choose a file.'
        : 'Check microphone access or choose a file.',
  );
  Future<void> stop() => run(() async {
    timer?.cancel();
    elapsed.stop();
    await meter?.cancel();
    meter = null;
    recording = false;
    XFile? file;
    if (video) {
      try {
        file = await camera!.stopVideoRecording();
      } finally {
        if (mounted) await closeCamera();
      }
    } else {
      final path = await mic!.stop();
      if (path != null) file = XFile(path);
    }
    if (file == null) {
      throw const ApiFailure(400, 'No recording saved. Try again.');
    }
    await accept(file, true);
  }, failure: 'Could not save the take. Try recording again.');
  Future<void> accept(XFile file, bool recorded) async {
    final size = await file.length();
    if (!mounted || size > maxBytes || size == 0) {
      await releaseTake(file.path, recorded);
      if (mounted) {
        throw ApiFailure(
          413,
          size == 0
              ? 'The recording is empty. Try again.'
              : 'Choose a recording up to 24 MB.',
        );
      }
      return;
    }
    setState(() {
      take = file;
      captured = recorded;
      if (!recorded) {
        video =
            (file.mimeType ?? '').startsWith('video/') ||
            RegExp(
              r'\.(mp4|webm|mov|m4v)$',
              caseSensitive: false,
            ).hasMatch(file.name);
      }
    });
  }

  Future<void> pick() => run(() async {
    const group = XTypeGroup(
      label: 'Recordings',
      extensions: [
        'mp3',
        'm4a',
        'wav',
        'aac',
        'ogg',
        'flac',
        'mp4',
        'mov',
        'webm',
        'm4v',
      ],
      mimeTypes: ['audio/*', 'video/*'],
      uniformTypeIdentifiers: ['public.audio', 'public.movie'],
    );
    final file = await openFile(acceptedTypeGroups: [group]);
    if (file != null && mounted) {
      await closeCamera();
      await accept(file, false);
    }
  }, failure: 'Could not open the file. Choose another recording.');
  Future<void> upload() => run(() async {
    final id = await widget.api.upload(take!, nonce);
    if (mounted) context.replace('/studio/$id');
  });
  Future<void> discard() async {
    final old = take;
    if (old == null || busy) return;
    final answer = await choose(context, 'Discard this take?', [
      'Discard',
      'Keep editing',
    ]);
    if (!mounted || answer != 0) return;
    setState(() {
      take = null;
      seconds = 0;
      error = null;
      nonce = const Uuid().v4();
    });
    await releaseTake(old.path, captured);
  }

  @override
  Widget build(BuildContext context) {
    final file = take;
    if (file != null) {
      return FeaturePage(
        'Review take',
        [
          ClipPlayer(key: ValueKey(nonce), local: file.path, video: video),
          space(22),
          label(captured ? 'Your recording' : file.name, size: 22),
          space(10),
          caption(
            'Only you can play this draft. Save it to your account to trim, style and share it.',
          ),
          space(15),
          if (error != null) caption(error!),
          if (busy) ...[
            const LinearProgressIndicator(),
            space(12),
            caption('Saving your private draft…'),
          ],
        ],
        trailing: IconButton(
          tooltip: 'Discard take',
          onPressed: busy ? null : discard,
          icon: const Icon(Icons.delete_outline),
        ),
        bottom: primary('Save private draft', busy ? null : upload),
        fallback: '/studio',
      );
    }
    final button = recording
        ? 'Stop recording'
        : video && camera == null
        ? 'Open camera'
        : 'Start recording';
    return FeaturePage(
      'Record a clip',
      [
        pills(['Audio', 'Video'], video ? 1 : 0, (i) {
          if (busy || recording || video == (i == 1)) return;
          unawaited(closeCamera());
          setState(() {
            video = i == 1;
            seconds = 0;
            error = null;
          });
        }),
        space(20),
        Container(
          height: (MediaQuery.sizeOf(context).height * .33).clamp(175, 330),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff412d55), panel],
            ),
          ),
          child: video
              ? camera != null
                    ? Center(child: CameraPreview(camera!))
                    : const Icon(
                        Icons.videocam_outlined,
                        size: 74,
                        color: accent,
                      )
              : recording
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final level in levels)
                        Container(
                          width: 3,
                          height: level * 132,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                )
              : const Icon(Icons.mic_none_rounded, size: 80, color: accent),
        ),
        space(18),
        label(clipTime(seconds * 1000), size: 36, center: true),
        space(8),
        caption(
          recording
              ? 'Recording · 90 second limit'
              : 'Up to 90 seconds · 24 MB',
          center: true,
        ),
        if (error != null) ...[space(14), caption(error!, center: true)],
        if (!recording) ...[
          space(16),
          TextButton.icon(
            onPressed: busy ? null : pick,
            icon: const Icon(Icons.folder_open_outlined),
            label: const Text('Choose a file'),
          ),
        ],
      ],
      fallback: '/studio',
      trailing: !recording && !busy
          ? action(
              'Creator studio',
              Icons.library_music_outlined,
              () => context.go('/studio'),
            )
          : null,
      bottom: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          const SizedBox(width: 48),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: button,
                  iconSize: 42,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xfff5b4a3),
                    foregroundColor: ink,
                    minimumSize: const Size.square(74),
                  ),
                  onPressed: busy
                      ? null
                      : recording
                      ? stop
                      : start,
                  icon: busy
                      ? const CircularProgressIndicator()
                      : Icon(
                          recording
                              ? Icons.stop_rounded
                              : video && camera == null
                              ? Icons.videocam_rounded
                              : Icons.fiber_manual_record,
                        ),
                ),
                space(5),
                caption(button, center: true),
              ],
            ),
          ),
          video && camera != null && !busy && !recording
              ? action(
                  'Switch camera',
                  Icons.cameraswitch_outlined,
                  () => run(() async {
                    lens++;
                    await initCamera();
                  }, failure: 'Cannot switch cameras.'),
                )
              : const SizedBox(width: 48),
        ],
      ),
    );
  }
}
