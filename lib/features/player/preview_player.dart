import 'dart:async';

import 'package:audio_session/audio_session.dart';

import 'mix_native.dart' if (dart.library.js_interop) 'mix_web.dart';
import 'sound.dart';
import 'player_preferences.dart';
import 'sleep_timer.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/storage/local_store.dart';
import '../catalog/music_catalog.dart';
import 'preview_queue_order.dart';
import 'system_media.dart';
import '../catalog/catalog.dart';
import 'listening_history.dart';

enum PreviewStatus { loading, playing, paused, unavailable }

typedef AudioPreview = ({Release release, PreviewStatus status});

final previewPlayerProvider = NotifierProvider<PreviewPlayer, AudioPreview?>(
  PreviewPlayer.new,
);

final previewSpeedProvider = NotifierProvider<PreviewSpeed, double>(
  PreviewSpeed.new,
);

class PreviewSpeed extends Notifier<double> {
  @override
  double build() => ref.watch(playerPreferencesProvider.select((p) => p.speed));

  void select(double speed) =>
      ref.read(playerPreferencesProvider.notifier).change(speed: speed);
}

class PreviewPlayer extends Notifier<AudioPreview?>
    implements PlaybackCommands {
  static const _key = 'sidewave.playback.v1';
  AudioPlayer? _player;
  int _request = 0;
  Duration _restored = Duration.zero;
  StreamSubscription<PlayerState>? _events;
  Timer? _saveTimer;
  SystemMedia? _media;
  String? _loadedId;
  Duration? _mixLength;
  final _deck = AudioDeck();
  final _clock = StreamController<Duration>.broadcast();
  StreamSubscription<AudioInterruptionEvent>? _interruptions;
  StreamSubscription<void>? _routeChanges;
  List<MixSpan> _spans = [];
  List<Release> _sequence = [];
  bool _inMix = false;
  bool _reading = false;
  int _index = 0;
  Timer? _ticks;
  bool _wasInterrupted = false;
  bool get _endOfTrack =>
      ref.read(sleepTimerProvider)?.duration == Duration.zero;

  Future<void> _observeSession() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final session = await AudioSession.instance;
      if (!ref.mounted) return;
      _interruptions = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          _wasInterrupted =
              _inMix &&
              (state?.status == PreviewStatus.playing ||
                  state?.status == PreviewStatus.loading);
          if (_wasInterrupted) unawaited(pause());
        } else if (_wasInterrupted) {
          _wasInterrupted = false;
          if (event.type != AudioInterruptionType.unknown) unawaited(resume());
        }
      });
      _routeChanges = session.becomingNoisyEventStream.listen((_) {
        _wasInterrupted = false;
        if (_inMix) unawaited(pause());
      });
    } catch (e) {
      debugPrint('Unable to monitor the audio session: $e');
    }
  }

  void _stopMix() {
    _ticks?.cancel();
    _ticks = null;
    if (_inMix) unawaited(_deck.send('stop'));
    _inMix = false;
    _spans = [];
    _sequence = [];
  }

  void _rebuild() {
    final active = state;
    if (active == null || active.status != PreviewStatus.playing) return;
    final token = _request;
    scheduleMicrotask(() {
      if (!ref.mounted ||
          token != _request ||
          state?.status != PreviewStatus.playing) {
        return;
      }
      _restored = position;
      _loadedId = null;
      state = (release: active.release, status: PreviewStatus.paused);
      unawaited(_start(active.release, continuation: true));
    });
  }

  Future<void> _startMix(
    Release track,
    Sound sound,
    Duration offset,
    int token,
    bool record,
  ) async {
    _stopMix();
    _inMix = true;
    _index = 0;
    _loadedId = null;
    _restored = offset;
    state = (release: track, status: PreviewStatus.loading);
    final order = ref.read(previewQueueOrderProvider);
    final tracks = <Release>[track];
    if (!_endOfTrack &&
        sound.mode != TransitionMode.standard &&
        order.repeat != QueueRepeat.one) {
      final start = order.indexOfId(track.id);
      for (final next in order.skip(start + 1)) {
        if (!MusicCatalog.expanded.tracks.any((r) => r.id == next.id)) break;
        tracks.add(next);
      }
    }
    final source = ref.read(musicProvider);
    final urls = [
      for (final t in tracks)
        (source.online ? source.media[t.id]?.audio.toString() : null) ??
            Uri.base.resolve('assets/assets/previews/${t.id}.mp3').toString(),
    ];
    final pending = _deck.send('load', {
      'ids': [for (final t in tracks) t.id],
      'urls': urls,
      'fade': sound.mode == TransitionMode.crossfade ? sound.fade : 0,
      'bands': sound.bands,
      'at': offset.inMilliseconds,
      'speed': ref.read(previewSpeedProvider),
    });
    final raw = (await Future.wait<dynamic>([
      pending,
      if (_player != null) _player!.pause(),
    ])).first;
    if (token != _request || !ref.mounted) return;
    _spans = MixSpan.parse(raw as List);
    if (_spans.length != tracks.length) {
      throw StateError('Invalid response from mixer');
    }
    _sequence = tracks;
    _mixLength = Duration(milliseconds: _spans.first.length.round());
    state = (release: track, status: PreviewStatus.playing);
    if (record) ref.read(listeningHistoryProvider.notifier).record(track.id);
    _checkpoint();
    _publish();
    _ticks = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _tickMix(token),
    );
    final latest = ref.read(soundProvider);
    if (latest.mode != sound.mode ||
        latest.fade != sound.fade ||
        ref.read(previewQueueOrderProvider) != order ||
        (_endOfTrack && tracks.length > 1)) {
      _rebuild();
    } else if (!listEquals(latest.bands, sound.bands)) {
      unawaited(_deck.send('tone', {'bands': latest.bands}));
    }
  }

  Future<void> _tickMix(int token) async {
    if (_reading || token != _request) return;
    _reading = true;
    try {
      final value = await _deck.send('read');
      if (token != _request || !ref.mounted || !_inMix) return;
      final elapsed = (value as num).toDouble();
      final index = MixSpan.indexAt(_spans, elapsed);
      if (index < 0) return;
      final span = _spans[index];
      _restored = Duration(milliseconds: (elapsed - span.start).round());
      if (index != _index) {
        for (var i = _index + 1; i <= index; i++) {
          ref.read(listeningHistoryProvider.notifier).record(_sequence[i].id);
        }
        _index = index;
        _mixLength = Duration(milliseconds: span.length.round());
        state = (release: _sequence[index], status: PreviewStatus.playing);
        _checkpoint();
        _publish();
      }
      _clock.add(_restored);
      if (elapsed >= span.start + span.length - .01) {
        _stopMix();
        await _complete();
      }
    } catch (e) {
      if (token == _request && ref.mounted && state != null) {
        _failed(state!.release, token, e);
      }
    } finally {
      _reading = false;
    }
  }

  @override
  AudioPreview? build() {
    final media = _media = ref.read(systemMediaProvider);
    if (media != null) media.target = this;
    ref.listen(
      previewSpeedProvider,
      (_, speed) => unawaited(_applySpeed(speed)),
    );
    unawaited(_observeSession());
    ref.listen(previewQueueOrderProvider, (_, _) {
      _publish();
      if (_inMix) _rebuild();
    });
    ref.listen(sleepTimerProvider, (old, next) {
      if (_inMix &&
          (old?.duration == Duration.zero) !=
              (next?.duration == Duration.zero)) {
        _rebuild();
      }
    });
    ref.listen(soundProvider, (old, next) {
      if (_inMix &&
          next.processed &&
          next.mode == old?.mode &&
          next.fade == old?.fade) {
        unawaited(_deck.send('tone', {'bands': next.bands}));
      } else if (_inMix || next.processed) {
        _rebuild();
      }
    });
    ref.onDispose(() {
      _request++;
      _saveTimer?.cancel();
      _ticks?.cancel();
      unawaited(_clock.close());
      unawaited(_interruptions?.cancel());
      unawaited(_routeChanges?.cancel());
      unawaited(_deck.send('close'));
      unawaited(_events?.cancel());
      unawaited(_player?.dispose());
      if (media?.target == this) {
        media!.target = null;
        media.reset();
      }
    });
    final saved = ref.read(localStoreProvider).read(_key);
    if (saved is! Map || saved['positionMs'] is! int) return null;
    final music = ref.read(musicProvider);
    final release = music.tracks
        .where((s) => s.id == saved['releaseId'])
        .firstOrNull;
    if (release == null ||
        ref.read(previewQueueOrderProvider).indexOfId(release.id) < 0) {
      return null;
    }
    final ms = saved['positionMs'] as int;
    final limit = music.media[release.id]?.duration.inMilliseconds;
    _restored = Duration(
      milliseconds: ms < 0 || (limit != null && ms >= limit) ? 0 : ms,
    );
    return (release: release, status: PreviewStatus.paused);
  }

  Stream<Duration> get positions => _inMix
      ? _clock.stream
      : _loadedId == null
      ? Stream.value(_restored)
      : _player?.positionStream ?? Stream.value(_restored);
  Duration get position =>
      _loadedId == null ? _restored : _player?.position ?? Duration.zero;
  Duration? get duration =>
      _mixLength ??
      _player?.duration ??
      ref.read(musicProvider).media[state?.release.id]?.duration;

  void _publish() {
    final media = _media, current = state;
    if (media == null || media.target != this) return;
    if (current == null || current.status == PreviewStatus.unavailable) {
      media.reset();
      return;
    }
    media.update(
      order: ref.read(previewQueueOrderProvider),
      release: current.release,
      catalog: ref.read(musicProvider),
      playing: current.status == PreviewStatus.playing,
      buffering:
          current.status == PreviewStatus.loading ||
          _player?.processingState == ProcessingState.buffering,
      position: position,
      length: duration,
      speed: ref.read(previewSpeedProvider),
    );
  }

  void _save({Duration? at}) {
    final current = state;
    final store = ref.read(localStoreProvider);
    if (current == null) {
      store.write(_key, <String, Object>{});
      return;
    }
    if (current.status == PreviewStatus.loading ||
        current.status == PreviewStatus.unavailable) {
      return;
    }
    final ms = (at ?? position).inMilliseconds.clamp(0, 86400000);
    final old = store.read(_key);
    if (old is Map &&
        old['releaseId'] == current.release.id &&
        old['positionMs'] == ms) {
      return;
    }
    store.write(_key, {'releaseId': current.release.id, 'positionMs': ms});
  }

  void _listen(PlayerState event) {
    if (!ref.mounted) return;
    final current = state;
    if (current == null ||
        current.release.id != _loadedId ||
        current.status == PreviewStatus.loading) {
      return;
    }
    if (event.processingState == ProcessingState.completed) {
      if (current.status == PreviewStatus.playing) unawaited(_complete());
      return;
    }
    if (current.status == PreviewStatus.playing && !event.playing) {
      _saveTimer?.cancel();
      state = (release: current.release, status: PreviewStatus.paused);
      _save();
    } else if (current.status == PreviewStatus.paused &&
        event.playing &&
        _player?.playing == true) {
      state = (release: current.release, status: PreviewStatus.playing);
      _checkpoint();
    }
    _publish();
  }

  void _checkpoint() {
    _saveTimer?.cancel();
    _save();
    _saveTimer = Timer.periodic(const Duration(seconds: 3), (_) => _save());
  }

  Future<void> _complete() async {
    final current = state!;
    final order = ref.read(previewQueueOrderProvider);
    final sleep = _endOfTrack;
    if (sleep) ref.read(sleepTimerProvider.notifier).cancel();
    final next = sleep
        ? null
        : order.destination(current.release.id, 1, automatic: true);
    _saveTimer?.cancel();
    state = (release: current.release, status: PreviewStatus.paused);
    _save(at: Duration.zero);
    // A completed web media element can still report playing. Invalidate
    // that source before replay, including repeat-one and single-item loops.
    // This also prevents late completion events from advancing twice.
    _loadedId = null;
    _restored = Duration.zero;
    if (next != null) {
      await _start(next, forceRecord: true);
      return;
    }
    final request = ++_request;
    try {
      await _player?.pause();
      if (request != _request) return;
      await _player?.seek(Duration.zero);
      if (request == _request) _publish();
    } catch (e) {
      _failed(current.release, request, e);
    }
  }

  @override
  Future<void> resume() async {
    final current = state;
    if (current != null) await start(current.release);
  }

  @override
  Future<void> skip(int delta) async {
    final order = ref.read(previewQueueOrderProvider);
    final next = order.destination(state?.release.id, delta);
    if (next != null) await start(next);
  }

  @override
  void setShuffle(bool enabled) {
    ref
        .read(previewQueueOrderProvider.notifier)
        .setShuffle(enabled, state?.release.id);
  }

  @override
  void setRepeat(QueueRepeat mode) {
    ref.read(previewQueueOrderProvider.notifier).setRepeat(mode);
  }

  /// Playing a row selects its containing collection. Pausing or resuming
  /// inside the active collection preserves the listener's shuffle order.
  Future<void> playFrom(
    Release track,
    List<Release> tracks, {
    required String source,
    required String title,
  }) async {
    final order = ref.read(previewQueueOrderProvider);
    final same =
        order.source == source &&
        order.title == title &&
        listEquals(
          (order.original ?? order).map((r) => r.id).toList(),
          tracks.map((r) => r.id).toList(),
        );
    if (same || (source == order.source && state?.release.id == track.id)) {
      return toggle(track);
    }
    if (!tracks.any((r) => r.id == track.id)) return;
    ref
        .read(previewQueueOrderProvider.notifier)
        .select(tracks, source: source, title: title);
    if (state?.release.id != track.id ||
        state?.status != PreviewStatus.playing) {
      await start(track);
    }
  }

  Future<void> toggle(Release release) async {
    if (state?.release.id == release.id &&
        state?.status == PreviewStatus.playing) {
      await pause();
    } else {
      await start(release);
    }
  }

  @override
  Future<void> pause() async {
    final current = state;
    if (current?.status == PreviewStatus.loading && _inMix) {
      _request++;
      _stopMix();
      _saveTimer?.cancel();
      state = (release: current!.release, status: PreviewStatus.paused);
      _save();
      _publish();
      return;
    }
    if (current == null || current.status != PreviewStatus.playing) return;
    final request = ++_request;
    _saveTimer?.cancel();
    _stopMix();
    state = (release: current.release, status: PreviewStatus.paused);
    _save();
    _publish();
    try {
      await _player?.pause();
    } catch (e) {
      _failed(current.release, request, e);
    }
  }

  Future<void> start(Release release) => _start(release);
  Future<void> _start(
    Release release, {
    bool continuation = false,
    bool forceRecord = false,
  }) async {
    if (ref.read(previewQueueOrderProvider).indexOfId(release.id) < 0) {
      ref.read(previewQueueOrderProvider.notifier).useCatalog();
    }
    final current = state;
    final same = current?.release.id == release.id;
    if (same &&
        (current?.status == PreviewStatus.loading ||
            current?.status == PreviewStatus.playing)) {
      return;
    }
    final request = ++_request;
    _saveTimer?.cancel();
    try {
      final sound = ref.read(soundProvider);
      final record =
          forceRecord ||
          (!continuation &&
              (!same ||
                  position == Duration.zero ||
                  current?.status == PreviewStatus.unavailable));
      if (sound.processed &&
          (kIsWeb || defaultTargetPlatform == TargetPlatform.iOS) &&
          MusicCatalog.expanded.tracks.any((t) => t.id == release.id) &&
          ref.read(musicProvider).tracks.any((t) => t.id == release.id)) {
        await _startMix(
          release,
          sound,
          same ? position : Duration.zero,
          request,
          record,
        );
        return;
      }
      _stopMix();
      _mixLength = null;
      final player = _player ??= AudioPlayer();
      _events ??= player.playerStateStream.listen(_listen);
      if (_loadedId != release.id ||
          current?.status == PreviewStatus.unavailable) {
        final startAt = same ? _restored : Duration.zero;
        _restored = Duration.zero;
        _loadedId = null;
        state = (release: release, status: PreviewStatus.loading);
        // The web plugin caches the playlist root between URL loads. Drop
        // its platform instance to keep the audio and current item in sync.
        if (kIsWeb && player.audioSource != null) {
          await player.stop();
        } else {
          await player.pause();
        }
        if (request != _request) return;
        final music = ref.read(musicProvider);
        final source = music.media[release.id];
        if (source != null && source.audio.scheme != "asset") {
          await player.setUrl(
            source.audio.toString(),
            initialPosition: startAt,
          );
        } else if (!music.online &&
            MusicCatalog.expanded.tracks.any(
              (track) => track.id == release.id,
            )) {
          await player.setAsset(
            'assets/previews/${release.id}.mp3',
            initialPosition: startAt,
          );
        } else {
          throw StateError('Recording unavailable');
        }
        if (request != _request) return;
        _loadedId = release.id;
      } else if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
      }
      if (request != _request) return;
      final speed = ref.read(previewSpeedProvider);
      if (player.speed != speed) await _applySpeed(speed);
      if (request != _request) return;
      state = (release: release, status: PreviewStatus.playing);
      final playback = player.play();
      _checkpoint();
      _publish();
      if (player.playing && record) {
        ref.read(listeningHistoryProvider.notifier).record(release.id);
      }
      unawaited(
        playback.catchError((Object e) => _failed(release, request, e)),
      );
    } catch (e) {
      _failed(release, request, e);
    }
  }

  Future<void> _applySpeed(double speed) async {
    try {
      if (_inMix) {
        await _deck.send('rate', {'speed': speed});
      } else {
        await _player?.setSpeed(speed);
      }
      if (ref.mounted) _publish();
    } catch (e) {
      debugPrint('Sidewave could not change preview speed: $e');
    }
  }

  @override
  Future<void> seek(Duration value) async {
    final current = state;
    if (current == null ||
        current.status == PreviewStatus.loading ||
        current.status == PreviewStatus.unavailable) {
      return;
    }
    final limit = duration;
    final target = value.isNegative
        ? Duration.zero
        : limit != null && value > limit
        ? limit
        : value;
    final request = _inMix ? ++_request : _request;
    try {
      if (_inMix) {
        await _startMix(
          current.release,
          ref.read(soundProvider),
          target,
          request,
          false,
        );
        return;
      }
      if (_loadedId == null) {
        _restored = target;
        state = (release: current.release, status: PreviewStatus.paused);
      } else {
        await _player?.seek(target);
      }
      if (request != _request) return;
      _save(at: target);
      _publish();
    } catch (e) {
      _failed(current.release, request, e);
    }
  }

  void _failed(Release release, int request, Object error) {
    if (request != _request) return;
    _saveTimer?.cancel();
    _loadedId = null;
    _stopMix();
    debugPrint('Sidewave preview error: $error');
    state = (release: release, status: PreviewStatus.unavailable);
    _publish();
  }

  @override
  Future<void> dismiss() async {
    _request++;
    _stopMix();
    _mixLength = null;
    _wasInterrupted = false;
    ref.read(sleepTimerProvider.notifier).cancel();
    _saveTimer?.cancel();
    _loadedId = null;
    _restored = Duration.zero;
    state = null;
    _save();
    _publish();
    try {
      await _player?.stop();
    } catch (e) {
      debugPrint('Sidewave could not stop preview: $e');
    }
  }
}
