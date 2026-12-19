import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<bool> saveCopy(String filename, String mime, Uint8List bytes) async {
  final url = web.URL.createObjectURL(
    web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime)),
  );
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  try {
    web.document.body?.appendChild(link);
    link.click();
    return true;
  } finally {
    link.remove();
    Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  }
}
