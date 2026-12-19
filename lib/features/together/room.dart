import 'dart:async';

import 'package:flutter/foundation.dart';

import '../account/account.dart';
import '../account/api.dart';

class Room extends ChangeNotifier {
  Room(AccountController account) : api = account.api, user = account.userId!;
  final AccountApi api;
  final int user;
  Json? snapshot;
  String? message;
  bool busy = false, closed = false, ready = false, reconnecting = false;
  Future<void>? _pending;
  final clock = Stopwatch();
  int travel = 0;
  bool get host => snapshot?['host'] == user;
  bool get playing => snapshot?['playing'] == true;
  int get index => snapshot?['index'] ?? 0;
  List<Json> get queue => (snapshot?['queue'] as List? ?? []).cast<Json>();
  List<Json> get people => (snapshot?['people'] as List? ?? []).cast<Json>();
  Json get track => queue[index];
  int get length => track['durationMs'];
  int get position => snapshot == null
      ? 0
      : ((snapshot!['position'] as int) +
                (playing ? clock.elapsedMilliseconds + travel : 0))
            .clamp(0, length);
  void emit() {
    if (!closed) notifyListeners();
  }

  @override
  void dispose() {
    closed = true;
    clock.stop();
    super.dispose();
  }

  Future<void> sync() {
    if (busy || closed || _pending != null) return Future.value();
    return _pending = _request({'action': 'sync'})
        .whenComplete(() => _pending = null);
  }

  Future<bool> act(String action, [Json args = const {}]) async {
    if (busy || closed) return false;
    final before = snapshot;
    final ordered = !const {
      'leave',
      'react',
      'vote',
      'accept',
      'decline',
    }.contains(action);
    busy = true;
    message = null;
    emit();
    try {
      await _pending;
      if (closed) return false;
      if (before?['id'] != snapshot?['id'] ||
          (ordered && before?['revision'] != snapshot?['revision'])) {
        message = 'The queue changed. Try again.';
        return false;
      }
      return await _request({
        'action': action,
        if (before != null) 'room': before['id'],
        if (before != null && ordered) 'revision': before['revision'],
        ...args,
      });
    } finally {
      busy = false;
      emit();
    }
  }

  Future<bool> _request(Json data) async {
    final watch = Stopwatch()..start();
    try {
      final response = await api
          .call('account/rooms', owner: user, data: data)
          .timeout(const Duration(seconds: 4));
      if (closed) return false;
      travel = (watch.elapsedMilliseconds ~/ 2).clamp(0, 750);
      final was = snapshot;
      snapshot = response['room'];
      if (was != null && snapshot == null && data['action'] == 'sync') {
        message = 'The session ended or your invitation expired.';
      }
      if (was != null && snapshot != null && was['host'] != user && host) {
        message = 'You are the new host.';
      }
      clock
        ..reset()
        ..start();
      reconnecting = false;
      return true;
    } on ApiFailure catch (e) {
      if (e.status == 401 ||
          e.status == 404 &&
              data['action'] != 'join' &&
              data['action'] != 'add') {
        snapshot = null;
      }
      if (e.status >= 500) {
        reconnecting = true;
      } else {
        message = e.message;
      }
      return false;
    } catch (_) {
      reconnecting = true;
      return false;
    } finally {
      ready = true;
      emit();
    }
  }
}
