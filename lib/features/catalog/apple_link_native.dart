import 'package:flutter/services.dart';

Future<bool> openSong(Uri link) async {
  try {
    return await const MethodChannel('app.sidewave/music')
            .invokeMethod<bool>('open', link.toString()) ??
        false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
