import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/widgets/feature_page.dart';
import '../account/api.dart';
import '../player/preview_player.dart';
import 'clip_api.dart';
import 'take_native.dart' if (dart.library.js_interop) 'take_web.dart';

class ClipPlayer extends ConsumerStatefulWidget {
  const ClipPlayer({
    super.key,
    this.local,
    this.api,
    this.clip,
    this.report,
    this.memberAudio,
    this.checkAccess,
    this.start = 0,
    this.end,
    this.video = false,
    this.art = 3,
    this.sticker = '',
  });
  final Future<({Uri uri, Map<String, String> headers})> Function()?
  memberAudio;
  final Future<void> Function()? checkAccess;
  final String? local;
  final ClipApi? api;
  final Json? clip;
  final int? report;
  final int start, art;
  final int? end;
  final bool video;
  final String sticker;
  @override
  ConsumerState<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends ConsumerState<ClipPlayer>
    with WidgetsBindingObserver {
  VideoPlayerController? player;
  String? error;
  bool busy = false, stopping = false;
  Timer? access;
  bool checking = false;
  int get position => player?.value.position.inMilliseconds ?? 0;
  bool get playing => player?.value.isPlaying == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    access?.cancel();
    final p = player;
    player = null;
    if (p != null) {
      p.removeListener(changed);
      unawaited(p.dispose());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(player?.pause());
  }

  @override
  void didUpdateWidget(covariant ClipPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.start != widget.start || oldWidget.end != widget.end) {
      unawaited(player?.pause());
      unawaited(player?.seekTo(Duration(milliseconds: widget.start)));
    }
  }

  Future<void> verify() async {
    if (widget.checkAccess != null) await widget.checkAccess!();
    final clip = widget.clip;
    if (clip != null) {
      await widget.api!.detail(
        clip['id'],
        revision: clip['revision'],
        report: widget.report,
      );
    }
  }

  Future<void> recheck() async {
    if (!playing || checking || !mounted) return;
    checking = true;
    try {
      await verify();
    } catch (e) {
      if (mounted) await fail(e);
    } finally {
      checking = false;
    }
  }

  Future<void> fail(Object e) async {
    access?.cancel();
    final p = player;
    player = null;
    p?.removeListener(changed);
    if (mounted) {
      setState(
        () => error = e is ApiFailure
            ? e.message
            : 'Playback failed. Try again or choose another recording.',
      );
    }
    await p?.dispose();
  }

  void changed() {
    if (!mounted || stopping) return;
    if (player?.value.hasError == true) {
      scheduleMicrotask(() {
        if (mounted && player?.value.hasError == true) {
          unawaited(fail(StateError('media')));
        }
      });
      return;
    }
    if (playing && widget.end != null && position >= widget.end!) {
      stopping = true;
      unawaited(
        player!.pause().whenComplete(() {
          stopping = false;
          if (mounted) setState(() {});
        }),
      );
    }
    setState(() {});
  }

  Future<void> toggle() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (playing) {
        await player!.pause();
        return;
      }
      await verify();
      if (!mounted) return;
      await ref.read(previewPlayerProvider.notifier).pause();
      if (!mounted) return;
      if (player == null) {
        final clip = widget.clip;
        if (widget.memberAudio != null) {
          final source = await widget.memberAudio!();
          if (!mounted) return;
          player = VideoPlayerController.networkUrl(
            source.uri,
            httpHeaders: source.headers,
          );
        } else if (clip == null) {
          player = localPlayer(widget.local!);
        } else {
          final api = widget.api!;
          final headers = await api.api.mediaHeaders(api.owner);
          if (!mounted) return;
          player = VideoPlayerController.networkUrl(
            api.api.endpoint(
              api.address(
                'play',
                clip['id'],
                revision: clip['revision'],
                report: widget.report,
              ),
            ),
            httpHeaders: headers,
          );
        }
        await player!.initialize().timeout(const Duration(seconds: 18));
        if (!mounted || player == null) return;
        player!.addListener(changed);
      }
      final p = player!;
      final limit = widget.end ?? p.value.duration.inMilliseconds;
      if (position < widget.start ||
          (limit > 0 && position >= limit - 50) ||
          p.value.isCompleted) {
        await p.seekTo(Duration(milliseconds: widget.start));
      }
      if (!mounted) return;
      await p.play();
      if (!mounted) return;
      access?.cancel();
      if (widget.clip != null || widget.checkAccess != null) {
        access = Timer.periodic(
          const Duration(seconds: 4),
          (_) => unawaited(recheck()),
        );
      }
    } catch (e) {
      if (mounted) await fail(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = player?.value.isInitialized ?? false;
    final duration = widget.end ?? player?.value.duration.inMilliseconds ?? 0;
    final elapsed = (position - widget.start).clamp(0, 90500);
    final span = (duration - widget.start).clamp(1, 90500);
    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 212,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff52386b), panel],
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.video && ready)
                AspectRatio(
                  aspectRatio: player!.value.aspectRatio,
                  child: VideoPlayer(player!),
                )
              else if (widget.video)
                const Icon(Icons.videocam_outlined, color: accent, size: 76)
              else
                sleeve(widget.art, 172),
              if (widget.sticker.isNotEmpty)
                Positioned(
                  left: 16,
                  bottom: 14,
                  right: 16,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        widget.sticker,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        space(10),
        Row(
          children: [
            if (busy)
              const SizedBox.square(
                dimension: 44,
                child: Padding(
                  padding: EdgeInsets.all(11),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              action(
                widget.memberAudio != null
                    ? (playing ? 'Pause Night Garden' : 'Play Night Garden')
                    : (playing ? 'Pause clip' : 'Play clip'),
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                toggle,
              ),
            Expanded(
              child: LinearProgressIndicator(
                value: (elapsed / span).clamp(0, 1),
                color: accent,
                backgroundColor: tonal,
                minHeight: 4,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 12),
            caption(
              duration > 0 && duration < 100000
                  ? '${clipTime(elapsed)} / ${clipTime(span)}'
                  : clipTime(elapsed),
            ),
          ],
        ),
        if (error != null) caption(error!, center: true),
      ],
    );
  }
}
