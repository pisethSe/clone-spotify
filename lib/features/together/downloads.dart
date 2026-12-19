import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../account/account.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import 'storage_native.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as files;

final downloadsProvider = Provider<Downloads>((ref) {
  final result = Downloads(ref.watch(accountProvider)!);
  ref.onDispose(result.dispose);
  return result;
});

class Downloads extends ChangeNotifier {
  Downloads(this.account, {this.permission = files.askPermission})
    : owner = (account.userId ?? account.offlineOwner)! {
    final raw = account.guest.read(key);
    if (raw is Map) {
      device = raw['id'] as String;
      cache.addAll((raw['saved'] as Map).cast<String, Json>());
      alerts = raw['alerts'] == true;
    } else {
      device = const Uuid().v4();
      persist();
    }
  }
  final AccountController account;
  final Future<bool> Function() permission;
  final int owner;
  late final String device;
  String get key => account.downloadsKey(owner);
  String file(String track) =>
      sha256.convert(utf8.encode('$key.$device.$track')).toString();
  final cache = <String, Json>{};
  List<Json> devices = [], grants = [];
  bool busy = false, alerts = false, closed = false, online = false;
  String? message, downloading;
  double progress = 0;
  bool get authenticated => account.userId == owner;
  Json? get current => devices.where((d) => d['id'] == device).firstOrNull;
  bool valid(String id) =>
      cache[id] != null &&
      DateTime.parse(cache[id]!['expires']).isAfter(DateTime.now());
  int get size => cache.values.fold(0, (v, g) => v + (g['size'] as int));
  void persist() {
    if (closed) return;
    account.guest.write(key, {'id': device, 'alerts': alerts, 'saved': cache});
  }

  Future<bool> clearAfterDeletion() async {
    var success = true;
    for (final track in {...cache.keys, ...catalog.map((e) => e.id)}) {
      try {
        await files.removeAudio(file(track));
      } catch (_) {
        success = false;
      }
    }
    cache.clear();
    try {
      await account.guest.remove(key);
    } catch (_) {
      success = false;
    }
    return success;
  }

  void emit() {
    if (!closed) notifyListeners();
  }

  @override
  void dispose() {
    closed = true;
    super.dispose();
  }

  Future<void> run(Future<void> Function() fn) async {
    if (closed || busy) return;
    busy = true;
    message = null;
    emit();
    try {
      await fn();
    } on ApiFailure catch (e) {
      message = e.message;
    } catch (_) {
      online = false;
      message = 'Could not connect or save to this device. Check your connection and free space.';
    } finally {
      busy = false;
      downloading = null;
      progress = 0;
      emit();
    }
  }

  Future<Json> _post(String action, [Json data = const {}]) async {
    if (!authenticated || closed) {
      throw const ApiFailure(401, 'Reconnect and sign in to manage downloads.');
    }
    final result = await account.api.call(
      'account/devices',
      owner: owner,
      data: {'action': action, 'id': device, ...data},
    );
    if (closed || !authenticated) throw const ApiFailure(401, 'Sign in again.');
    online = true;
    devices = (result['devices'] as List).cast<Json>();
    grants = (result['grants'] as List).cast<Json>();
    alerts = current?['alerts'] == true;
    for (final id in cache.keys.toList()) {
      if (grant(id) == null) {
        cache.remove(id);
        try {
          await files.removeAudio(file(id));
        } catch (_) {}
      }
    }
    persist();
    return result;
  }

  Json? grant(String id) => grants
      .where((g) => g['device'] == device && g['track'] == id)
      .firstOrNull;
  Future<void> refresh() => run(() async {
    if (!authenticated) {
      online = false;
      message = 'Offline · Only saved previews are available.';
      return;
    }
    final saved = cache.isNotEmpty;
    await _post('check');
    if (saved && current == null) {
      message = 'This device was removed. Register again to save music.';
    }
  });
  Future<void> register() =>
      _post('register', {'label': kIsWeb ? 'Web browser' : 'This iPhone'});
  Future<void> change(String action, [Json data = const {}]) => run(() async {
    if (action == 'register') {
      await register();
      return;
    }
    if (action == 'alerts' && data['enabled'] == true) {
      bool allowed = false;
      try {
        allowed = await permission();
      } catch (_) {}
      if (!allowed) {
        message = 'Notifications are off. Allow them in your device settings to receive alerts.';
        return;
      }
    }
    await _post(action, data);
  });
  Future<void> remove(String id) => run(() async {
    await files.removeAudio(file(id));
    cache.remove(id);
    persist();
    if (authenticated) {
      try {
        await _post('forget', {'track': id});
      } catch (_) {
        message = 'Removed from this device. The server grant will expire automatically.';
      }
    }
  });
  Future<void> download(Release item) => run(() async {
    downloading = item.id;
    emit();
    if (current == null) await register();
    final data = await _post('grant', {'track': item.id});
    final info = data['download'] as Json;
    final url = account.api.endpoint('').resolve(info['path']);
    if (url.origin != account.api.endpoint('').origin ||
        !url.path.startsWith('/_cdn/static/')) {
      throw const ApiFailure(400, 'Invalid track location.');
    }
    final client = http.Client();
    try {
      final res = await client
          .send(http.Request('GET', url)..followRedirects = false)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        throw const ApiFailure(404, 'Track unavailable. Try again.');
      }
      final bytes = BytesBuilder(copy: false);
      final size = info['size'] as int;
      await for (final chunk in res.stream.timeout(
        const Duration(seconds: 12),
      )) {
        if (closed) return;
        bytes.add(chunk);
        if (bytes.length > size) {
          throw const ApiFailure(409, 'Audio changed. Retry the download.');
        }
        progress = bytes.length / size;
        emit();
      }
      final data = bytes.takeBytes();
      if (size != data.length ||
          sha256.convert(data).toString() != info['hash']) {
        throw const ApiFailure(409, 'Incomplete download. Please retry.');
      }
      final rights = grant(item.id);
      if (rights == null || !authenticated || closed) return;
      await files.saveAudio(file(item.id), data);
      if (closed) return;
      cache[item.id] = {
        'expires': rights['expires'],
        'size': size,
        'hash': info['hash'],
      };
      persist();
      await account.guest.flush();
      if (alerts && !closed) {
        try {
          await files.notifySaved(item.title);
        } catch (_) {}
      }
    } finally {
      client.close();
    }
  });
  Future<String?> source(String id) async {
    if (!valid(id)) return null;
    final uri = await files.localAudio(file(id), cache[id]!['hash']);
    if (uri == null) {
      cache.remove(id);
      persist();
      message = 'File missing or damaged. Download the track again.';
      emit();
    }
    return uri;
  }
}
