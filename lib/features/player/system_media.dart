import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog/album_data.dart';

import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import 'preview_queue_order.dart';

final systemMediaProvider = Provider<SystemMedia?>((_) => null);

abstract interface class PlaybackCommands {
  Future<void> resume();
  Future<void> pause();
  Future<void> skip(int delta);
  Future<void> seek(Duration position);
  Future<void> dismiss();
  void setRepeat(QueueRepeat mode);
  void setShuffle(bool enabled);
}

/// iOS owns one media session per process. The active Riverpod scope
/// attaches its player and detaches it when the account changes.
class SystemMedia extends BaseAudioHandler {
  SystemMedia({Map<String, String> coverPaths = const {}})
    : _covers = {
        for (final album in albumData)
          for (final id in [
            album['single'] as String,
            for (final track in album['tracks'] as List) track['id'] as String,
          ])
            if (coverPaths[album['cover'].toString()] case final String path
                when path.startsWith('/'))
              id: Uri.file(path),
      };

  final Map<String, Uri> _covers;
  PlaybackCommands? target;
  static Future<Map<String, String>> _loadArt() async {
    try {
      return await const MethodChannel('app.sidewave/artwork')
              .invokeMapMethod<String, String>('coverFiles') ??
          const {};
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }

  static Future<SystemMedia?> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;
    try {
      final paths = await _loadArt();
      final media = await AudioService.init<SystemMedia>(
        builder: () => SystemMedia(coverPaths: paths),
      );
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      return media;
    } catch (e) {
      debugPrint('System controls unavailable: $e');
      return null;
    }
  }

  @override
  Future<void> play() async {
    await target?.resume();
  }

  @override
  Future<void> pause() async {
    await target?.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    await target?.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    await target?.skip(1);
  }

  @override
  Future<void> skipToPrevious() async {
    await target?.skip(-1);
  }

  @override
  Future<void> stop() async {
    await target?.dismiss();
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    target?.setRepeat(switch (repeatMode) {
      AudioServiceRepeatMode.none => QueueRepeat.off,
      AudioServiceRepeatMode.one => QueueRepeat.one,
      _ => QueueRepeat.all,
    });
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    target?.setShuffle(shuffleMode != AudioServiceShuffleMode.none);
  }

  void reset() {
    mediaItem.add(null);
    queue.add([]);
    playbackState.add(
      PlaybackState(processingState: AudioProcessingState.idle),
    );
  }

  void spoken({
    required String id,
    required String title,
    required String series,
    required bool playing,
    required Duration position,
    required Duration length,
    required double rate,
  }) {
    final item = MediaItem(
      id: 'spoken:$id',
      title: title,
      artist: series,
      duration: length,
    );
    queue.add([item]);
    mediaItem.add(item);
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.seek},
        queueIndex: 0,
        playing: playing,
        updatePosition: position,
        speed: rate,
        processingState: AudioProcessingState.ready,
      ),
    );
  }

  void update({
    required PlaybackQueue order,
    required Release release,
    required MusicCatalog catalog,
    required bool playing,
    required bool buffering,
    required Duration position,
    required Duration? length,
    required double speed,
  }) {
    final index = order.indexWhere((r) => r.id == release.id);
    MediaItem item(Release track) => MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: catalog.media[track.id]?.album,
      artUri: catalog.previews[track.id]?.artwork ?? _covers[track.id],
      duration: track.id == release.id
          ? length
          : catalog.media[track.id]?.duration,
    );
    queue.add(order.map(item).toList());
    mediaItem.add(item(release));
    playbackState.add(
      PlaybackState(
        controls: [
          if (order.destination(release.id, -1) != null)
            MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          if (order.destination(release.id, 1) != null) MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.setRepeatMode,
          MediaAction.setShuffleMode,
        },
        repeatMode: switch (order.repeat) {
          QueueRepeat.off => AudioServiceRepeatMode.none,
          QueueRepeat.all => AudioServiceRepeatMode.all,
          QueueRepeat.one => AudioServiceRepeatMode.one,
        },
        shuffleMode: order.shuffled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        queueIndex: index < 0 ? null : index,
        playing: playing,
        updatePosition: position,
        speed: speed,
        processingState: buffering
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
      ),
    );
  }
}
