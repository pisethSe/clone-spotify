import '../account/account.dart';
import '../account/api.dart';

typedef Member = ({int id, String name, String role});
typedef PendingInvite = ({String id, String role, DateTime expires});

class SharedMix {
  SharedMix.fromJson(Json data)
    : id = data['id'] as String,
      name = data['name'] as String,
      revision = data['revision'] as int,
      role = data['role'] as String,
      tracks = List<String>.unmodifiable(data['releaseIds'] as List),
      members = List.unmodifiable(
        (data['members'] as List).cast<Json>().map(
          (m) => (
            id: m['id'] as int,
            name: m['name'] as String,
            role: m['role'] as String,
          ),
        ),
      ),
      invites = List.unmodifiable(
        (data['invites'] as List).cast<Json>().map(
          (v) => (
            id: v['id'] as String,
            role: v['role'] as String,
            expires: DateTime.parse(v['expires'] as String).toLocal(),
          ),
        ),
      );
  final String id, name, role;
  final int revision;
  final List<String> tracks;
  final List<Member> members;
  final List<PendingInvite> invites;
  bool get owner => role == 'owner';
  bool get editable => owner || role == 'editor';

  // Keep the version visible when the command started. A background refresh
  // must never relabel an older draft with a newer version.
  Json command(String action, [Json fields = const {}]) => {
    ...fields,
    'action': action,
    'id': id,
    'revision': revision,
  };
  Json edit({String? title, List<String>? order}) =>
      command('edit', {'name': title ?? name, 'releaseIds': order ?? tracks});
}

class SharedPlaylists {
  SharedPlaylists(AccountController account)
    : api = account.api,
      user = account.userId!;
  final AccountApi api;
  final int user;
  static const path = 'account/shared';

  Future<List<SharedMix>> load([String? id]) async {
    final url = id == null ? path : '$path?id=${Uri.encodeQueryComponent(id)}';
    final res = await api.call(url, owner: user);
    return (res['playlists'] as List)
        .cast<Json>()
        .map(SharedMix.fromJson)
        .toList();
  }

  Future<Json> send(Json data) => api.call(path, owner: user, data: data);
}

String roleName(String role) => switch (role) {
  'owner' => 'Owner',
  'editor' => 'Editor',
  _ => 'Viewer',
};
