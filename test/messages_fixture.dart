import 'dart:typed_data';

import 'package:sidewave/features/account/api.dart';

class MessagesFixture extends AccountApi {
  MessagesFixture()
    : super(secure: false, origin: Uri.parse('http://localhost:8080'));
  final actions = <Json>[];
  bool enabled = true;
  final muted = <String>{'discussion'};
  static const shared = {
    'type': 'playlist',
    'name': 'After hours',
    'tracks': ['violet-skies', 'glass-hours', 'night-service'],
  };
  static const me = {'id': 3, 'name': 'Alex Park', 'handle': 'alexpark'};
  static const uma = {
    'id': 7,
    'name': 'Uma Rivera',
    'handle': 'umawaves',
    'canMessage': true,
  };
  static const friends = [
    uma,
    {'id': 8, 'name': 'Noah Bell', 'handle': 'noahbell'},
    {'id': 9, 'name': 'Mina Lee', 'handle': 'leemina'},
    {'id': 10, 'name': 'Kai Lin', 'handle': 'kailin'},
  ];
  static const messages = [
    'I made this for the ride home',
    'Join my listening session',
    'Shared song · Blue Hour',
    'Are we still on for tonight?',
  ];
  final sent = <Json>[];
  String ago(int n) =>
      DateTime.now().subtract(Duration(minutes: n)).toUtc().toIso8601String();
  @override
  Future<Json> call(
    String route, {
    Json? data,
    int? owner,
    Uint8List? recording,
  }) async {
    if (data != null) actions.add(data);
    if (route == 'account/notifications') {
      if (data?['action'] == 'toggle') {
        final key = data!['category'] as String;
        if (!muted.remove(key)) muted.add(key);
      }
      if (data?['action'] == 'master') enabled = data!['enabled'];
      return {
        'enabled': enabled,
        'muted': muted.toList(),
        'registered': false,
        'configured': false,
      };
    }
    if (route == 'account/rooms') return {'room': null};
    if (data?['action'] == 'message') {
      sent.insert(0, {
        ...data!,
        'sender': 3,
        'recipient': 7,
        'id': 500 + sent.length,
        'seen': false,
        'sentAt': ago(0),
      });
    }
    if (data != null) return {'ok': true};
    final view = Uri.parse(route).queryParameters['view'];
    return {
      'me': me,
      'person': uma,
      'unread': 3,
      'messagesUnread': 3,
      'requests': 0,
      'more': false,
      'hostRoom': 'demo',
      'rows': switch (view) {
        'chat' => [
          ...sent,
          {
            'id': 54,
            'body': messages.first,
            'attachment': shared,
            'sender': 7,
            'recipient': 3,
            'sentAt': ago(2),
            'seen': true,
          },
          {
            'id': 53,
            'body': 'One more for the mix',
            'attachment': {'type': 'song', 'id': 'glass-hours'},
            'sender': 3,
            'recipient': 7,
            'sentAt': ago(5),
            'seen': true,
          },
          {
            'id': 52,
            'body': 'Join my listening session',
            'attachment': {'type': 'party', 'id': 'demo'},
            'sender': 7,
            'recipient': 3,
            'sentAt': ago(8),
            'seen': true,
          },
        ],
        'inbox' => [
          for (final (i, p) in friends.indexed)
            {
              ...p,
              'unread': i < 2 ? 2 - i : 0,
              'body': messages[i],
              'sender': p['id'],
              'sentAt': ago(i * 18 + 2),
            },
        ],
        'notifications' => [
          for (final (i, p) in friends.indexed)
            {
              ...p,
              'author': p['id'],
              'id': 80 - i,
              'sentAt': ago(i * 21 + 1),
              'kind': i == 3 ? 'follow' : 'message',
              'media': ['playlist', 'party', 'song', null][i],
              'seen': i == 3,
            },
        ],
        _ => [],
      },
    };
  }
}
