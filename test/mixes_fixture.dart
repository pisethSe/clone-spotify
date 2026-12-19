import 'dart:typed_data';

import 'package:sidewave/features/account/api.dart';

import 'messages_fixture.dart';

class MixFixture extends MessagesFixture {
  final requests = <Json>[];
  static const mine = {
    ...MessagesFixture.me,
    'title': 'City lights',
    'tracks': ['neon-rain', 'glass-hours', 'violet-skies', 'night-service'],
    'common': <String>[],
    'hearts': 5,
    'liked': false,
    'revision': 1,
  };
  static const sets = [
    {
      ...MessagesFixture.uma,
      'title': 'Window seat',
      'tracks': ['glass-hours', 'neon-rain', 'blue-hour', 'open-window'],
      'common': ['glass-hours', 'neon-rain'],
      'hearts': 12,
      'liked': true,
      'revision': 2,
      'relation': 'following',
      'bio': 'Tiny venues and long train rides.',
      'hasMix': true,
      'followers': 23,
      'following': 16,
      'private': false,
    },
    {
      'id': 8,
      'name': 'Noah Bell',
      'handle': 'noahbell',
      'title': 'Night bus',
      'tracks': ['night-service', 'the-long-way', 'slow-motion', 'soft-tides'],
      'common': ['night-service'],
      'hearts': 8,
      'liked': false,
      'revision': 3,
      'relation': 'none',
    },
    {
      'id': 9,
      'name': 'Mina Lee',
      'handle': 'leemina',
      'title': 'Soft focus',
      'tracks': ['soft-tides', 'after-the-bridge', 'blue-hour', 'open-window'],
      'common': <String>[],
      'hearts': 19,
      'liked': false,
      'revision': 4,
      'relation': 'following',
    },
  ];
  bool liked = true, declined = false;
  @override
  Future<Json> call(
    String route, {
    Json? data,
    int? owner,
    Uint8List? recording,
  }) async {
    final self = {
      ...MessagesFixture.me,
      'listed': true,
      'revision': 1,
      'private': false,
    };
    if (route.startsWith('account/social?view=person')) {
      return {'me': self, 'person': sets.first, 'rows': []};
    }
    if (route == 'account/friend-activity') {
      return {
        'profile': true,
        'enabled': true,
        'activity': [
          for (final (i, p) in sets.indexed)
            {
              ...p,
              'playedAt': ago(12 + i * 17),
              'title': ['Neon Rain', 'Night Service', 'Blue Hour'][i],
              'track': ['neon-rain', 'night-service', 'blue-hour'][i],
            },
        ],
      };
    }
    if (route != 'account/mixes') {
      return super.call(route, data: data, owner: owner, recording: recording);
    }
    final q = data!;
    requests.add(q);
    switch (q['action']) {
      case 'browse':
        return {
          'me': self,
          'mine': mine,
          'pending': 1,
          'mixes': [
            for (final m in sets)
              if ((q['mode'] == 'discover' ||
                      (q['mode'] == 'following' &&
                          m['relation'] == 'following') ||
                      (q['mode'] == 'liked' && m['liked'] == true)) &&
                  m['title'].toString().toLowerCase().contains(
                    q['query'].toString().toLowerCase(),
                  ))
                m,
          ],
        };
      case 'detail':
        final m = q['who'] == 3
            ? mine
            : sets.firstWhere((m) => m['id'] == q['who']);
        return {
          'me': self,
          'mix': {...m, 'liked': liked},
          'profile': m,
        };
      case 'heart':
        liked = q['liked'];
        return {'ok': true};
      case 'inbox':
        final expires = DateTime.now()
            .add(const Duration(hours: 20, minutes: 30))
            .toUtc()
            .toIso8601String();
        return {
          'me': self,
          'invites': [
            if (!declined)
              {
                'title': 'Long way home',
                'id': 'invite',
                'sent': false,
                'name': 'Uma Rivera',
                'handle': 'umawaves',
                'peer': 7,
                'role': 'editor',
                'expires': expires,
              },
            {
              'title': 'After hours',
              'id': 'sent',
              'sent': true,
              'name': 'Noah Bell',
              'handle': 'noahbell',
              'peer': 8,
              'role': 'viewer',
              'expires': expires,
            },
          ],
        };
      case 'respond':
        declined = true;
        return {'ok': true};
      case 'friends':
        return {
          'me': self,
          'friends': [
            MessagesFixture.uma,
            {...sets[1], 'invitation': 'sent', 'role': 'viewer'},
            sets[2],
          ],
        };
      default:
        return {'ok': true};
    }
  }
}
