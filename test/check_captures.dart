// Run after test/screen_review.dart for a complete set of screen captures.
// dart run test/check_captures.dart build/review
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

void main(List<String> args) {
  final extended = args.contains('--large-text');
  final paths = args.where((a) => a != '--large-text');
  final root = paths.isEmpty ? 'build/review' : paths.single;
  final document = File('docs/screens.md').readAsStringSync();
  final ids = RegExp(
    r'^- (\d\d\.\d\d)\s+',
    multiLine: true,
  ).allMatches(document).map((match) => match[1]!).toList();
  if (ids.length != 234 || ids.toSet().length != ids.length) {
    throw StateError('Expected 234 unique IDs in docs/screens.md');
  }
  for (final (w, h, percent) in [
    (320, 568, 100),
    (393, 852, 100),
    (430, 932, 100),
    if (extended) ...[(320, 568, 175), (393, 852, 200)],
  ]) {
    final digests = <String, String>{};
    final dir = Directory(percent == 100 ? '$root/$w' : '$root/$w-$percent');
    final files = dir.listSync().whereType<File>().where(
      (file) => file.path.endsWith('.png'),
    );
    if (files.length != ids.length) {
      throw StateError(
        'Expected ${ids.length} PNG files in ${dir.path}, got ${files.length}',
      );
    }
    for (final id in ids) {
      final path = '${dir.path}/$id.png';
      final png = File(path).readAsBytesSync();
      final bytes = ByteData.sublistView(png);
      if (bytes.getUint32(0) != 0x89504e47 ||
          bytes.getUint32(16) != w ||
          bytes.getUint32(20) != h) {
        throw StateError('$path is not a $w × $h PNG');
      }
      final key = sha256.convert(png).toString();
      if (digests.containsKey(key)) {
        throw StateError('$id duplicates ${digests[key]} at $w × $h');
      }
      digests[key] = id;
    }
    stdout.writeln(
      '$w × $h at $percent% verified ${ids.length} distinct captures',
    );
  }
}
