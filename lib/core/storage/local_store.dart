import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore(null));

class LocalStore {
  LocalStore(this._preferences);

  final SharedPreferences? _preferences;
  Future<void> _pending = Future<void>.value();

  Object? read(String key) {
    final value = _preferences?.get(key);
    if (value is! String) return null;
    try {
      return jsonDecode(value);
    } on FormatException {
      return null;
    }
  }

  void write(String key, Object value) {
    final preferences = _preferences;
    if (preferences == null) return;
    final encoded = jsonEncode(value);
    _pending = _pending.then((_) async {
      try {
        if (!await preferences.setString(key, encoded)) {
          debugPrint('Sidewave could not save $key.');
        }
      } catch (error) {
        debugPrint('Sidewave could not save $key: $error');
      }
    });
  }

  Future<void> remove(String key) async {
    await flush();
    await _preferences?.remove(key);
  }

  Future<void> flush() => _pending;
}
