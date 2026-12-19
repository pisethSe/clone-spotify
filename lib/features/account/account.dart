import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import 'api.dart';
import '../player/player_preferences.dart';

final accountProvider = Provider<AccountController?>((ref) => null);
const _profile = 'sidewave.profile.v1', _preferences = 'sidewave.listening.v1';
const fields = {
  playerPreferenceKey: 'playerPrefs',
  'sidewave.artistPrefs.v1': 'artistPrefs',
  'sidewave.spoken.v1': 'spoken',
  'sidewave.saved.v1': 'saved',
  'sidewave.playlists.v1': 'playlists',
  'sidewave.organizer.v1': 'organizer',
  'sidewave.savedEpisodes.v1': 'savedEpisodes',
  'sidewave.events.v1': 'savedEvents',
  'sidewave.history.v1': 'history',
  'sidewave.plays.v1': 'plays',
  'sidewave.sound.v1': 'sound',
  'sidewave.hidden.v1': 'hiddenRecommendations',
  'sidewave.daily.v1': 'dailyMix',
  'sidewave.discovery.v1': 'discovery',
  'sidewave.searchActivity.v1': 'searchActivity',
  'sidewave.searchPause.v1': 'searchPaused',
  'sidewave.goal.v1': 'goal',
  'sidewave.ratings.v1': 'ratings',
  'sidewave.queueOrder.v1': 'queueOrder',
  'sidewave.queueSettings.v1': 'queueSettings',
  'sidewave.playback.v1': 'playback',
};

/// Scope every controller to one listener. Device-only fields never leave
/// this store, and guest preferences are never overwritten with account data.
class AccountStore extends LocalStore {
  AccountStore(Json data, String displayName, this.changed) : super(null) {
    final p = (data['profile'] as Json?) ?? {};
    _local[_profile] = {
      'displayName': p['name'] ?? displayName,
      'onboarded': p['complete'] ?? false,
      'reduceMotion': p['reduceMotion'] ?? false,
    };
    _local[_preferences] = {
      'artists': p['artists'] ?? [],
      'podcasts': p['podcasts'] ?? [],
    };
    for (final entry in fields.entries) {
      if (entry.key == playerPreferenceKey) {
        _local[entry.key] = encodePlayerPreferences(
          decodePlayerPreferences(data[entry.value]),
        );
        continue;
      }
      _local[entry.key] =
          data[entry.value] ??
          switch (entry.value) {
            'organizer' => {'sort': 'newest', 'folders': [], 'items': []},
            'sound' => {
              'mode': 'standard',
              'fade': 1000,
              'bands': [0, 0, 0],
            },
            'discovery' => {
              'balance': 'balanced',
              'history': true,
              'feedback': <String, String>{},
              'weekly': null,
            },
            'artistPrefs' => {
              'alerts': [],
              'read': [],
              'wishlist': <String, String>{},
              'contribute': false,
            },
            'spoken' => {
              'speed': 1.0,
              'progress': [],
              'marks': [],
              'books': [],
            },
            'goal' => 4,
            'searchPaused' => false,
            'searchActivity' => {'enabled': false, 'picks': <Object>[]},
            'ratings' => <String, int>{},
            'playback' || 'queueSettings' || 'dailyMix' => null,
            _ => [],
          };
    }
  }
  final VoidCallback changed;
  final Json _local = {};
  @override
  Object? read(String key) => _local[key];
  @override
  void write(String key, Object value) {
    _local[key] = key == 'sidewave.playback.v1' && value is Map && value.isEmpty
        ? null
        : value;
    if (fields.containsKey(key) || key == _profile || key == _preferences) {
      changed();
    }
  }

  Json document() {
    final profile = _local[_profile] as Map;
    return {
      'profile': {
        'name': profile['displayName'],
        'complete': profile['onboarded'],
        'reduceMotion': profile['reduceMotion'],
        ...(_local[_preferences] as Json),
      },
      for (final e in fields.entries) e.value: _local[e.key],
    };
  }
}

enum SyncState { ready, pending, saving, loading, failed, conflict, expired }

class AccountController extends ChangeNotifier {
  AccountController(this.api, this.guest);
  final AccountApi api;
  final LocalStore guest;
  final generation = ValueNotifier<int>(0);
  LocalStore get store => _store ?? guest;
  AccountStore? _store;
  String? email;
  int? userId;
  int revision = 0;
  SyncState status = SyncState.ready;
  String message = '';
  String? receipt;
  String? nextRoute;
  Timer? _timer;
  int _edits = 0, _synced = 0;
  bool get dirty => _synced != _edits;
  bool get signedIn => userId != null;
  bool get busy => status == SyncState.saving || status == SyncState.loading;
  String _name = '';

  String get offlineKey => 'offline.last.${api.endpoint('').origin}';
  String downloadsKey(int owner) =>
      'offline.v1.${api.endpoint('').origin}.$owner';
  int? offlineOwner;
  void _offerOffline() {
    final id = guest.read(offlineKey);
    if (id is int && id > 0) {
      final value = guest.read(downloadsKey(id));
      if (value is! Map ||
          value['saved'] is! Map ||
          (value['saved'] as Map).isEmpty) {
        return;
      }
      offlineOwner = id;
      nextRoute = '/offline';
    }
  }

  Future<void> restore() async {
    try {
      final response = await api.call('auth/session');
      await _open(response['user'] as Json, launch: true);
    } on ApiFailure catch (e) {
      if (e.status == 401) {
        guest.write(offlineKey, 0);
      }
      if (e.status != 401) {
        if (e.status >= 500) _offerOffline();
        message = 'Account unavailable. Using your guest profile.';
      }
    } catch (_) {
      _offerOffline();
      message = 'Account unavailable. Using your guest profile.';
    }
  }

  Future<void> authenticate(
    String email,
    String password, {
    String? name,
  }) async {
    final response = await api.call(
      name == null ? 'auth/login_with_password' : 'auth/register_with_password',
      data: {'email': email, 'password': password, 'displayName': ?name},
    );
    await _open(response['user'] as Json);
  }

  Future<void> _open(Json user, {bool launch = false}) async {
    final id = user['id'] as int;
    final remote = await api.call('account/library', owner: id);
    final name = user['displayName'] as String? ?? '';
    _name = name.length <= 32
        ? name
        : String.fromCharCodes(name.runes.take(16));
    offlineOwner = null;
    guest.write(offlineKey, id);
    userId = id;
    email = user['email'] as String;
    _replace(remote, launch: launch);
  }

  void _replace(Json remote, {bool launch = false}) {
    _timer?.cancel();
    _edits = _synced = 0;
    receipt = null;
    revision = remote['revision'] as int;
    _store = AccountStore((remote['data'] as Json?) ?? {}, _name, _changed);
    status = SyncState.ready;
    message = '';
    if (!launch) {
      nextRoute = ((_store!.read(_profile) as Map)['onboarded'] == true)
          ? '/home'
          : '/setup';
      generation.value++;
    }
    notifyListeners();
  }

  void _changed() {
    if (!signedIn) return;
    _edits++;
    if (busy ||
        status == SyncState.conflict ||
        status == SyncState.expired ||
        status == SyncState.failed) {
      return;
    }
    status = SyncState.pending;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), sync);
    notifyListeners();
  }

  Future<void> sync() async {
    if (!dirty ||
        !signedIn ||
        busy ||
        status == SyncState.conflict ||
        status == SyncState.expired) {
      return;
    }
    _timer?.cancel();
    final sent = _edits;
    status = SyncState.saving;
    notifyListeners();
    try {
      final result = await api.call(
        'account/library',
        owner: userId,
        data: {'revision': revision, 'data': _store!.document()},
      );
      revision = result['revision'] as int;
      _synced = sent;
      status = SyncState.ready;
      message = '';
      if (dirty) {
        await sync();
        return;
      }
    } catch (e) {
      _failure(e);
    }
    notifyListeners();
  }

  void _failure(Object err) {
    status = switch (err) {
      ApiFailure(status: 409) => SyncState.conflict,
      ApiFailure(status: 401 || 403) => SyncState.expired,
      _ => SyncState.failed,
    };
    message = err is ApiFailure
        ? err.message
        : 'Sync failed. Check your connection and retry.';
  }

  Future<void> reload() async {
    if (busy || !signedIn) return;
    final before = _edits;
    _timer?.cancel();
    status = SyncState.loading;
    notifyListeners();
    try {
      final remote = await api.call('account/library', owner: userId);
      if (before != _edits) {
        throw const ApiFailure(
          409,
          'Changes made while refreshing are still on this device.',
        );
      }
      _replace(remote);
    } catch (e) {
      _failure(e);
      notifyListeners();
    }
  }

  Future<void> signOut({bool discard = false}) async {
    if (busy || dirty && !discard) return;
    _timer?.cancel();
    status = SyncState.loading;
    notifyListeners();
    try {
      await api.call('auth/logout', data: {});
    } catch (e) {
      if (e is! ApiFailure || e.status != 401) {
        _failure(e);
        notifyListeners();
        return;
      }
    }
    await _finishSignOut();
  }

  Future<void> deleteAccount(
    String password,
    String confirmation,
    Future<bool> Function() erase,
  ) async {
    if (!signedIn || busy) {
      throw const ApiFailure(409, 'Wait for account changes to finish.');
    }
    _timer?.cancel();
    status = SyncState.loading;
    notifyListeners();
    try {
      final result = await api.call(
        'account/privacy',
        owner: userId,
        data: {
          'action': 'delete',
          'password': password,
          'confirmation': confirmation,
        },
      );
      if (result['deleted'] != true) {
        throw const ApiFailure(409, 'Deletion could not be confirmed.');
      }
    } catch (_) {
      status = dirty ? SyncState.pending : SyncState.ready;
      if (dirty) _timer = Timer(const Duration(milliseconds: 300), sync);
      notifyListeners();
      rethrow;
    }
    var cleared = false;
    try {
      cleared = await erase();
    } catch (_) {}
    await _finishSignOut(
      destination: cleared ? '/deleted' : '/deleted?cleanup=1',
    );
  }

  Future<void> _finishSignOut({String destination = '/'}) async {
    guest.write(offlineKey, 0);
    await guest.flush();
    _store = null;
    email = null;
    userId = null;
    _name = '';
    receipt = null;
    _edits = _synced = revision = 0;
    message = '';
    status = SyncState.ready;
    nextRoute = destination;
    generation.value++;
    notifyListeners();
  }

  Future<void> submit(String requestId, String category, String text) async {
    if (!signedIn) throw const ApiFailure(401, 'Sign in to send feedback.');
    final id = userId;
    final response = await api.call(
      'account/feedback',
      owner: id,
      data: {'requestId': requestId, 'category': category, 'message': text},
    );
    if (id == userId) receipt = response['id'] as String;
  }

  @override
  void dispose() {
    _timer?.cancel();
    generation.dispose();
    api.close();
    super.dispose();
  }
}
