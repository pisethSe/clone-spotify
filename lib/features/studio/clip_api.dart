import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../account/api.dart';
import '../account/account.dart';

const audiences = {
  'private': 'Only me',
  'followers': 'Followers only',
  'community': 'Community',
};
const reports = ['Spam', 'Harassment', 'Rights concern', 'Other'];
const maxBytes = 24 * 1024 * 1024;

String clipTime(num ms) {
  final seconds = (ms / 1000).round();
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String clipError(Object e) =>
    e is ApiFailure ? e.message : 'Check your connection and try again.';

class ClipApi {
  ClipApi(AccountController account)
    : api = account.api,
      owner = account.userId!;
  final AccountApi api;
  final int owner;
  static const path = 'account/clips';

  Future<Json> list(String view, {int? before}) => api.call(
    '$path?view=$view${before == null ? "" : "&before=$before"}',
    owner: owner,
  );
  String address(String view, int id, {int? revision, int? report}) => Uri(
    path: path,
    queryParameters: {
      'view': view,
      'id': '$id',
      if (revision != null) 'revision': '$revision',
      if (report != null) 'report': '$report',
    },
  ).toString();
  Future<Json> detail(int id, {int? revision, int? report}) => api.call(
    address('detail', id, revision: revision, report: report),
    owner: owner,
  );
  Future<Json> write(Json clip, String action, [Json extra = const {}]) =>
      api.call(
        path,
        owner: owner,
        data: {
          'id': clip['id'],
          'revision': clip['revision'],
          'action': action,
          ...extra,
        },
      );
  Future<int> upload(XFile file, String nonce) async {
    if (await file.length() > maxBytes) {
      throw const ApiFailure(413, 'Choose a recording up to 24 MB.');
    }
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.isEmpty) throw const ApiFailure(422, 'The recording is empty.');
    final reply = await api.call(
      '$path/upload?nonce=$nonce',
      owner: owner,
      recording: bytes,
    );
    return reply['id'] as int;
  }
}
