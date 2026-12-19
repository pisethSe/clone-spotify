import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../account/account.dart';
import '../together/storage_native.dart'
    if (dart.library.js_interop) '../together/storage_web.dart'
    as files;
import 'shelf.dart';

final copiesProvider = NotifierProvider<Copies, Set<String>>(Copies.new);
final copyingProvider = NotifierProvider<Copying, String?>(Copying.new);

class Copying extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

class Copies extends Notifier<Set<String>> {
  late LocalStore store;
  late String key;
  @override
  Set<String> build() {
    final a = ref.watch(accountProvider);
    store = a?.guest ?? ref.read(localStoreProvider);
    key =
        'sidewave.spoken.files.${a?.userId == null ? 'guest' : a!.downloadsKey(a.userId!)}';
    final value = store.read(key);
    return value is List
        ? value.whereType<String>().where(spokenParts.containsKey).toSet()
        : {};
  }

  String _file(Part t) =>
      sha256.convert(utf8.encode('$key.${t.id}')).toString();
  void _update(Set<String> next) {
    state = next;
    store.write(key, next.toList());
  }

  Future<void> toggle(Part t) async {
    if (ref.read(copyingProvider) != null) return;
    final busy = ref.read(copyingProvider.notifier);
    busy.set(t.id);
    final file = _file(t);
    try {
      if (state.contains(t.id)) {
        await files.removeAudio(file);
        if (ref.mounted) _update({...state}..remove(t.id));
      } else {
        final data = await rootBundle.load(t.asset);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        if (!ref.mounted) return;
        if (sha256.convert(bytes).toString() != t.sha) {
          throw StateError('Incomplete download');
        }
        await files.saveAudio(file, bytes);
        if (!ref.mounted) {
          await files.removeAudio(file);
          return;
        }
        _update({...state, t.id});
      }
    } finally {
      if (ref.mounted) busy.set(null);
    }
  }

  Future<String?> getFile(Part t) async {
    if (!state.contains(t.id)) return null;
    final file = _file(t);
    final url = await files.localAudio(file, t.sha);
    if (url == null && ref.mounted) _update({...state}..remove(t.id));
    return url;
  }

  Future<bool> clear() async {
    var ok = true;
    for (final t in spokenParts.values) {
      try {
        await files.removeAudio(_file(t));
      } catch (_) {
        ok = false;
      }
    }
    await store.remove(key);
    if (ref.mounted) state = {};
    return ok;
  }
}

void releaseFile(String? url) {
  if (url != null) files.releaseAudio(url);
}
