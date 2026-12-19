import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import '../player/sleep_timer.dart';
import '../player/system_media.dart';
import 'shelf.dart';
import 'copies.dart';

enum VoiceStatus { loading, playing, paused, failed }

typedef Voice = ({Part part, VoiceStatus status, int ms});
final voiceProvider = NotifierProvider<VoicePlayer, Voice?>(VoicePlayer.new);
final bedtimeProvider = NotifierProvider<Bedtime, DateTime?>(Bedtime.new);

class Bedtime extends Notifier<DateTime?> {
  Timer? timer;
  @override
  DateTime? build() {
    ref.onDispose(() => timer?.cancel());
    return null;
  }

  bool get atEnd => state?.millisecondsSinceEpoch == 0;
  void set(Duration? length) {
    timer?.cancel();
    state = length == null
        ? null
        : length == Duration.zero
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : DateTime.now().add(length);
    if (length != null && length > Duration.zero) {
      timer = Timer(length, () {
        state = null;
        unawaited(ref.read(voiceProvider.notifier).pause());
      });
    }
  }
}

/// Each load owns a player. Replacing it cancels old streams and releases
/// browser object URLs even when the user skips while a file is loading.
class VoicePlayer extends Notifier<Voice?> implements PlaybackCommands {
  AudioPlayer? _audio;
  String? _url;
  int _load = 0;
  StreamSubscription<PlayerState>? _events;
  StreamSubscription<Duration>? _clock;
  SystemMedia? _system;
  @override
  Voice? build() {
    final media = _system = ref.read(systemMediaProvider);
    ref.listen(previewPlayerProvider, (_, next) {
      if (state != null &&
          (next?.status == PreviewStatus.loading ||
              next?.status == PreviewStatus.playing)) {
        unawaited(dismiss());
      }
    });
    ref.onDispose(() {
      _load++;
      _drop();
      if (media?.target == this) {
        media!.target = null;
        media.reset();
      }
    });
    return null;
  }

  void _drop() {
    unawaited(_events?.cancel());
    unawaited(_clock?.cancel());
    unawaited(_audio?.dispose());
    _audio = null;
    releaseFile(_url);
    _url = null;
  }

  bool _valid(int token) => ref.mounted && token == _load;
  void _write({bool finished = false}) {
    final v = state;
    if (v == null ||
        v.status == VoiceStatus.failed ||
        v.status == VoiceStatus.loading) {
      return;
    }
    ref
        .read(shelfProvider.notifier)
        .record(v.part, finished ? v.part.ms - 1 : v.ms, done: finished);
  }

  void _publish() {
    final v = state;
    if (v == null || _system?.target != this) return;
    _system!.spoken(
      id: v.part.id,
      title: v.part.title,
      series: v.part.series,
      playing: v.status == VoiceStatus.playing,
      position: Duration(milliseconds: v.ms),
      length: Duration(milliseconds: v.part.ms),
      rate: ref.read(shelfProvider).speed,
    );
  }

  void _fail(int token) {
    if (!_valid(token) || state == null) return;
    final v = state!;
    _load++;
    _drop();
    state = (part: v.part, status: VoiceStatus.failed, ms: v.ms);
    if (_system?.target == this) _system!.reset();
  }

  void _play(AudioPlayer player, int token) {
    unawaited(player.play().catchError((Object _) => _fail(token)));
  }

  Future<void> open(Part part, {int? at, bool rollover = false}) async {
    final pos = (at ?? ref.read(shelfProvider).resume(part)).clamp(
      0,
      part.ms - 1,
    );
    if (!rollover) {
      _write();
    }
    final token = ++_load;
    _drop();
    state = (part: part, status: VoiceStatus.loading, ms: pos);
    try {
      final music = ref.read(previewPlayerProvider.notifier);
      ref.read(sleepTimerProvider.notifier).cancel();
      if (ref.read(previewPlayerProvider)?.status == PreviewStatus.loading) {
        await music.dismiss();
      } else {
        await music.pause();
      }
      if (!_valid(token)) return;
      final file = await ref.read(copiesProvider.notifier).getFile(part);
      if (!_valid(token)) {
        releaseFile(file);
        return;
      }
      _url = file;
      final player = _audio = AudioPlayer();
      final offset = Duration(milliseconds: pos);
      if (file != null) {
        await player.setUrl(file, initialPosition: offset);
      } else {
        await player.setAsset(part.asset, initialPosition: offset);
      }
      if (!_valid(token)) return;
      await player.setSpeed(ref.read(shelfProvider).speed);
      if (!_valid(token)) return;
      _system?.target = this;
      state = (part: part, status: VoiceStatus.playing, ms: pos);
      _write();
      _publish();
      _play(player, token);
      _events = player.playerStateStream.listen((event) {
        if (!_valid(token) || state == null) return;
        if (event.processingState == ProcessingState.completed) {
          if (state!.status == VoiceStatus.playing) _complete();
        } else if (!event.playing &&
            state!.status == VoiceStatus.playing &&
            event.processingState == ProcessingState.ready) {
          state = (part: part, status: VoiceStatus.paused, ms: state!.ms);
          _write();
          _publish();
        }
      }, onError: (Object _) => _fail(token));
      _clock = player.positionStream.listen((pos) {
        if (!_valid(token) || state?.status != VoiceStatus.playing) return;
        final ms = pos.inMilliseconds.clamp(0, part.ms - 1);
        final old = state!.ms;
        if ((ms - old).abs() < 150) return;
        state = (part: part, status: VoiceStatus.playing, ms: ms);
        if (old ~/ 3000 != ms ~/ 3000) _write();
      });
    } catch (_) {
      _fail(token);
    }
  }

  void _complete() {
    final v = state!;
    _write(finished: true);
    final timer = ref.read(bedtimeProvider.notifier);
    final advance = v.part.next != null && !timer.atEnd;
    if (timer.atEnd) timer.set(null);
    if (advance) {
      unawaited(open(v.part.next!, at: 0, rollover: true));
    } else {
      _load++;
      _drop();
      state = null;
      if (_system?.target == this) _system!.reset();
      _system?.target = ref.read(previewPlayerProvider.notifier);
      timer.set(null);
    }
  }

  Future<void> toggle(Part part) async {
    if (state?.part != part) {
      await open(part);
      return;
    }
    if (state?.status == VoiceStatus.playing) {
      await pause();
    } else if (state?.status != VoiceStatus.loading) {
      await resume();
    }
  }

  @override
  Future<void> pause() async {
    final v = state;
    if (v == null) return;
    if (v.status == VoiceStatus.loading) {
      _load++;
      _drop();
    } else if (v.status != VoiceStatus.playing) {
      return;
    }
    state = (part: v.part, status: VoiceStatus.paused, ms: v.ms);
    _write();
    _publish();
    final token = _load;
    try {
      await _audio?.pause();
    } catch (_) {
      _fail(token);
    }
  }

  @override
  Future<void> resume() async {
    final v = state;
    if (v == null ||
        v.status == VoiceStatus.loading ||
        v.status == VoiceStatus.playing) {
      return;
    }
    if (_audio == null) {
      await open(v.part, at: v.ms);
      return;
    }
    state = (part: v.part, status: VoiceStatus.playing, ms: v.ms);
    _play(_audio!, _load);
    _publish();
  }

  @override
  Future<void> seek(Duration position) async {
    final v = state;
    if (v == null || v.status == VoiceStatus.loading) return;
    final ms = position.inMilliseconds.clamp(0, v.part.ms - 1);
    state = (part: v.part, status: v.status, ms: ms);
    _write();
    _publish();
    final token = _load;
    try {
      await _audio?.seek(Duration(milliseconds: ms));
    } catch (_) {
      _fail(token);
    }
  }

  Future<void> speed(double rate) async {
    if (!speeds.contains(rate)) return;
    ref.read(shelfProvider.notifier).setSpeed(rate);
    final token = _load;
    try {
      await _audio?.setSpeed(rate);
      if (_valid(token)) _publish();
    } catch (_) {
      _fail(token);
    }
  }

  @override
  Future<void> skip(int delta) =>
      seek(Duration(milliseconds: (state?.ms ?? 0) + delta * 15000));
  @override
  Future<void> dismiss() async {
    _write();
    _load++;
    _drop();
    state = null;
    ref.read(bedtimeProvider.notifier).set(null);
    if (_system?.target == this) {
      _system!.reset();
      _system!.target = ref.read(previewPlayerProvider.notifier);
    }
  }

  @override
  void setRepeat(QueueRepeat mode) {}
  @override
  void setShuffle(bool enabled) {}
}
