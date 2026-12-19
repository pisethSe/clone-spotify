import 'package:flutter/services.dart';

class AudioDeck {
  static const _channel = MethodChannel('app.sidewave/mixer');
  bool _opened = false;
  Future<dynamic> send(
    String method, [
    Map<String, dynamic> args = const {},
  ]) async {
    if (method == 'load') _opened = true;
    if (!_opened) return null;
    if (method == 'close') _opened = false;
    return _channel.invokeMethod(method, args);
  }
}
