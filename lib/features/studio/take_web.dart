import 'package:web/web.dart' as web;
import 'package:video_player/video_player.dart';

Future<String> recordingPath(String nonce) async => '';
VideoPlayerController localPlayer(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));
Future<void> releaseTake(String path, bool captured) async {
  if (path.startsWith('blob:')) web.URL.revokeObjectURL(path);
}
