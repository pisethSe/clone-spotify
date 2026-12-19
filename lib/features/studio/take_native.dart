import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

Future<String> recordingPath(String nonce) async =>
    '${(await getTemporaryDirectory()).path}/take-$nonce.m4a';
VideoPlayerController localPlayer(String path) =>
    VideoPlayerController.file(File(path));
Future<void> releaseTake(String path, bool captured) async {
  if (!captured) return;
  try {
    await File(path).delete();
  } on FileSystemException {
    /* Temporary file already reclaimed. */
  }
}
