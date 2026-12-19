import 'package:crypto/crypto.dart';

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<web.Cache> _cache() =>
    web.window.caches.open('sidewave-music-v1').toDart;
JSString _key(String key) =>
    Uri.base.resolve('/offline-cache/$key.mp3').toString().toJS;
Future<void> saveAudio(String key, Uint8List data) async {
  final cache = await _cache();
  await cache
      .put(
        _key(key),
        web.Response(
          data.toJS,
          web.ResponseInit(
            headers: {'Content-Type': 'audio/mpeg'}.jsify() as JSObject,
          ),
        ),
      )
      .toDart;
}

Future<void> removeAudio(String key) async {
  await (await _cache()).delete(_key(key)).toDart;
}

Future<String?> localAudio(String key, String expected) async {
  final hit = await (await _cache()).match(_key(key)).toDart;
  if (hit == null) return null;
  final blob = await hit.blob().toDart;
  final bytes = (await blob.arrayBuffer().toDart).toDart.asUint8List();
  if (sha256.convert(bytes).toString() != expected) return null;
  return web.URL.createObjectURL(blob);
}

void releaseAudio(String path) {
  if (path.startsWith('blob:')) web.URL.revokeObjectURL(path);
}

Future<bool> askPermission() async =>
    (await web.Notification.requestPermission().toDart).toDart == 'granted';
Future<void> notifySaved(String title) async {
  if (web.Notification.permission == 'granted') {
    web.Notification(
      'Download complete',
      web.NotificationOptions(body: '$title is available offline.'),
    );
  }
}
