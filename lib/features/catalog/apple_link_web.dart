import 'package:web/web.dart' as web;

Future<bool> openSong(Uri link) async {
  web.window.open(link.toString(), '_blank', 'noopener,noreferrer');
  return true;
}
