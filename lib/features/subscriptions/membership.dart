import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account.dart';
import '../account/api.dart';

class AppleStore {
  static const bridge = MethodChannel('app.sidewave/store');
  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  void listen(void Function(Map value)? onUpdate) {
    if (!supported) return;
    bridge.setMethodCallHandler(
      onUpdate == null
          ? null
          : (call) async {
              if (call.method == 'transaction') onUpdate(call.arguments as Map);
            },
    );
  }

  Future<dynamic> call(String name, [Map<String, String>? args]) =>
      bridge.invokeMethod(name, args);
}

final membershipProvider = Provider<Membership?>((ref) {
  final account = ref.watch(accountProvider);
  if (account == null || !account.signedIn) return null;
  final result = Membership(account);
  ref.onDispose(result.dispose);
  return result;
});

class Membership extends ChangeNotifier with WidgetsBindingObserver {
  Membership(AccountController account, {AppleStore? apple})
    : owner = account.userId!,
      api = account.api,
      store = apple ?? AppleStore() {
    WidgetsBinding.instance.addObserver(this);
    store.listen(_receive);
  }
  final int owner;
  final AccountApi api;
  final AppleStore store;
  static const path = 'account/membership';
  Json? state;
  String? message;
  bool busy = false, _closed = false;
  final prices = <String, String>{};
  final List<Map> _queue = [];
  bool get access => state?['access'] == true;
  String get mode => state?['mode'] ?? 'Disabled';
  String get plan => state?['plan'] ?? 'Free';
  String get status => state?['status'] ?? 'free';
  bool get demo => mode == 'Demo';
  bool get apple =>
      store.supported && (mode == 'Sandbox' || mode == 'Production');
  Map? get pair => state?['pair'] as Map?;
  String? price(String plan) => demo
      ? (plan == 'Individual' ? r'$9.99' : r'$13.99')
      : prices[state?['products']?[plan]];

  @override
  void dispose() {
    _closed = true;
    _queue.clear();
    store.listen(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && this.state != null && !busy) {
      unawaited(refresh(sync: apple));
    }
  }

  void _receive(Map packet) {
    if (_closed) return;
    _queue.add(packet);
    _drain();
  }

  void _drain() {
    if (_closed || busy || !apple || _queue.isEmpty) return;
    final item = _queue.removeAt(0);
    if (item['token'] != state?['accountToken']) {
      scheduleMicrotask(_drain);
      return;
    }
    unawaited(
      _run(() async {
        await _deliver(item);
      }),
    );
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_closed || busy) return false;
    busy = true;
    message = null;
    notifyListeners();
    try {
      await action();
      return !_closed;
    } catch (error) {
      message = error is ApiFailure
          ? error.message
          : error is PlatformException
          ? 'Could not reach the App Store. Try again.'
          : 'Check your connection and try again.';
      return false;
    } finally {
      busy = false;
      if (!_closed) {
        notifyListeners();
        scheduleMicrotask(_drain);
      }
    }
  }

  Future<void> _request([Json? data]) async {
    final value = await api.call(path, owner: owner, data: data);
    if (!_closed) state = value;
  }

  Future<bool> refresh({bool sync = false}) => _run(() async {
    await _request();
    if (_closed || !apple) return;
    if (sync) await _restore(false);
    if (_closed) return;
    final values = await store.call('products') as Map;
    prices
      ..clear()
      ..addAll(values.cast<String, String>());
    if (prices.isEmpty) {
      message = 'No subscription prices are available from the App Store.';
    }
  });
  Future<void> _deliver(Map packet) async {
    if (_closed) return;
    if (!apple ||
        packet['token'] == null ||
        packet['token'] != state?['accountToken']) {
      throw const ApiFailure(
        409,
        'Sign in to the Sidewave account that purchased this plan.',
      );
    }
    await _request({'action': 'verify', 'transaction': packet['jws']});
    if (_closed) return;
    await store.call('finish', {
      'id': packet['id'] as String,
      'token': packet['token'] as String,
    });
  }

  Future<void> _restore(bool explicit) async {
    final receipts = await store.call(explicit ? 'restore' : 'pending') as List;
    bool other = false;
    for (final item in receipts.cast<Map>()) {
      if (_closed) return;
      if (item['token'] != state?['accountToken']) {
        other = true;
        continue;
      }
      await _deliver(item);
    }
    if (explicit && !access && other) {
      message = 'Sign in to the Sidewave account that purchased this plan.';
    }
  }

  Future<bool> restore() => _run(() async {
    await _request();
    if (_closed) return;
    if (apple) {
      await _restore(true);
    } else if (!demo) {
      message = 'Restore purchases on your iPhone.';
      return;
    }
    message ??= access
        ? 'Your membership is up to date.'
        : 'No active purchases were found.';
  });
  Future<bool> purchase(String selected) async {
    var accepted = false;
    final done = await _run(() async {
      if (demo) {
        await _request({'action': 'purchase', 'plan': selected});
        accepted = true;
        return;
      }
      if (!apple || price(selected) == null) {
        message = 'This plan is unavailable on this device.';
        return;
      }
      final result = await store.call('purchase', {
        'mode': mode,
        'token': state!['accountToken'] as String,
        'product': state!['products'][selected] as String,
        'price': price(selected)!,
      }) as Map;
      if (_closed) return;
      if (result['status'] == 'cancelled') {
        message = 'Purchase canceled. Your plan is unchanged.';
        return;
      }
      if (result['status'] == 'pending') {
        message = 'Waiting for Apple to approve the purchase.';
        return;
      }
      await _deliver(result);
      accepted = true;
      if (plan != selected) message = 'Your current plan is unchanged. Check the effective date with Apple.';
    });
    return done && accepted && access && plan == selected;
  }

  Future<bool> change(String action, {String? handle}) => _run(() async {
    await _request({'action': action, 'handle': ?handle});
  });
  Future<bool> manage() => _run(() async {
    if (!apple) return;
    await store.call('manage');
    await _request();
    if (!_closed) await _restore(false);
  });
  Future<void> checkPlayback() async {
    if (_closed) throw const ApiFailure(403, 'Sign in again to continue.');
    final value = await api.call(path, owner: owner);
    if (_closed || value['access'] != true) {
      throw const ApiFailure(403, 'Refresh your membership to continue.');
    }
  }
}
