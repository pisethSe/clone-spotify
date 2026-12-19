import 'dart:typed_data';

import 'package:sidewave/features/account/api.dart';
import 'package:sidewave/features/catalog/catalog.dart';

/// Deterministic room states for review. Web integration tests use two real accounts.
class PartyFixture extends AccountApi {
  PartyFixture()
    : super(secure: false, origin: Uri.parse('http://localhost:8080'));
  bool live = false, guest = false, enabled = true, invited = true;
  final actions = <Json>[];
  final votes = <String>{'2'};
  @override
  Future<Json> call(
    String route, {
    Json? data,
    int? owner,
    Uint8List? recording,
  }) async {
    if (data != null) actions.add(data);
    if (route == 'account/friend-activity') {
      if (data?['action'] == 'set') enabled = data!['enabled'];
      return {
        'profile': true,
        'enabled': enabled,
        'activity': [
          for (final (i, name) in [
            'Uma Rivera',
            'Jamie Park',
            'Noah Bell',
          ].indexed)
            {
              'name': name,
              'handle': 'friend$i',
              'title': catalog[i + 2].title,
              'track': catalog[i + 2].id,
              'playedAt': DateTime.now()
                  .subtract(Duration(minutes: [2, 17, 126][i]))
                  .toIso8601String(),
            },
        ],
      };
    }
    if (route != 'account/rooms') return {};
    if (data?['action'] == 'create') live = true;
    if (data?['action'] == 'vote') {
      final key = data!['entry'] as String;
      if (!votes.remove(key)) votes.add(key);
    }
    if (['accept', 'decline'].contains(data?['action'])) invited = false;
    return {
      'room': !live
          ? null
          : {
              'id': 'demo',
              'revision': 3,
              'host': guest ? 4 : 3,
              'code': guest ? null : '7B084DF92C',
              'index': 0,
              'position': 2150,
              'playing': false,
              'queue': [
                for (final i in [0, 1, 2, 4])
                  {
                    'title': catalog[i].title,
                    'id': catalog[i].id,
                    'durationMs': 5800,
                    'entry': '$i',
                    'votes':
                        (i == 2
                            ? 2
                            : i == 1
                            ? 1
                            : 0) +
                        (votes.contains('$i') ? 1 : 0),
                    'voted': votes.contains('$i'),
                  },
              ],
              'people': [
                {'id': 3, 'name': 'Alex', 'online': true},
                {'id': 4, 'name': 'Uma', 'online': true, 'reaction': 'fire'},
                {'id': 5, 'name': 'Jamie', 'online': true, 'reaction': 'heart'},
                {'id': 6, 'name': 'Noah', 'online': true},
              ],
              if (guest && invited)
                'offer': {
                  'id': 'after',
                  'name': 'After hours',
                  'role': 'editor',
                },
            },
    };
  }
}
