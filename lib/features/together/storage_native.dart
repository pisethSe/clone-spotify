import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

Future<File> _file(String key) async {
  final base = await getApplicationSupportDirectory();
  return File('${base.path}/sidewave-downloads/$key.mp3');
}

Future<void> saveAudio(String key, Uint8List data) async {
  final file = await _file(key);
  await file.parent.create(recursive: true);
  final staging = File('${file.path}.part');
  try {
    await staging.writeAsBytes(data, flush: true);
    await staging.rename(file.path);
  } finally {
    if (await staging.exists()) await staging.delete();
  }
}

Future<void> removeAudio(String key) async {
  final file = await _file(key);
  if (await file.exists()) await file.delete();
}

Future<String?> localAudio(String key, String expected) async {
  final file = await _file(key);
  if (!await file.exists() ||
      sha256.convert(await file.readAsBytes()).toString() != expected) {
    return null;
  }
  return file.uri.toString();
}

void releaseAudio(String path) {}
const _alerts = MethodChannel('app.sidewave/download-alerts');
Future<bool> askPermission() async =>
    Platform.isIOS && await _alerts.invokeMethod<bool>('request') == true;
Future<void> notifySaved(String title) async {
  if (Platform.isIOS) await _alerts.invokeMethod<void>('saved', title);
}
