import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

Future<bool> saveCopy(String filename, String mime, Uint8List bytes) async {
  if (!Platform.isIOS) {
    throw UnsupportedError('Export is available on iOS and web.');
  }
  final directory = await (await getTemporaryDirectory()).createTemp(
    'sidewave-export-',
  );
  try {
    final file = File('${directory.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    return await const MethodChannel('app.sidewave/files')
            .invokeMethod<bool>('share', file.path) ??
        false;
  } finally {
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}
