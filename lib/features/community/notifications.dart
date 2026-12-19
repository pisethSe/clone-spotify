import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../account/api.dart';

class CommunityPush {
  static const channel = MethodChannel('app.sidewave/push');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static Future<Json> change(AccountController account, Json data) => account
      .api
      .call('account/notifications', data: data, owner: account.userId);
  static Future<void> initialize(
    AccountController account,
    VoidCallback open,
  ) async {
    final owner = account.userId;
    if (!supported || owner == null) return;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'activity' && account.userId == owner) open();
    });
    try {
      if (await channel.invokeMethod<bool>('ready') == true &&
          account.userId == owner) {
        open();
      }
      final settings = await change(account, {'action': 'get'});
      if (settings['registered'] != true || owner != account.userId) return;
      final token = await channel.invokeMethod<String>('refresh');
      if (owner != account.userId) return;
      await change(
        account,
        token == null
            ? {'action': 'disable'}
            : {'action': 'register', 'token': token},
      );
    } catch (_) {
      /* A launch with no network or no profile can still open the library. */
    }
  }
}

class NotificationSettingsPage extends ConsumerStatefulWidget {
  const NotificationSettingsPage({super.key});
  @override
  ConsumerState<NotificationSettingsPage> createState() => _Settings();
}

class _Settings extends ConsumerState<NotificationSettingsPage> {
  late final account = ref.read(accountProvider);
  Json? prefs;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    if (account?.signedIn == true) save();
  }

  Future<void> save([Json data = const {'action': 'get'}]) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final owner = account!.userId;
      if (data['action'] == 'register') {
        final token = await CommunityPush.channel.invokeMethod<String>(
          'register',
        );
        if (!mounted || account!.userId != owner) return;
        if (token == null) {
          error = 'Allow notifications for Sidewave in iPhone Settings to continue.';
          return;
        }
        data = {...data, 'token': token};
      }
      prefs = await CommunityPush.change(account!, data);
    } catch (e) {
      error = e is ApiFailure
          ? e.message
          : 'Couldn’t update notifications. Try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget toggle(
    String title,
    String detail,
    bool value,
    ValueChanged<bool>? handler,
  ) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: label(title),
    subtitle: caption(detail),
    value: value,
    onChanged: busy ? null : handler,
  );
  @override
  Widget build(BuildContext context) {
    final enabled = prefs?['enabled'] == true;
    final ready = prefs?['configured'] == true;
    final registered = prefs?['registered'] == true;
    return FeaturePage('Notification settings', [
      if (account?.signedIn != true)
        primary('Sign in', () => context.push('/login'))
      else ...[
        if (error != null) ...[
          caption(error!),
          space(10),
          TextButton(onPressed: save, child: const Text('Retry')),
          if (prefs == null)
            primary(
              'Community profile',
              () => context.push('/community/settings'),
            ),
        ],
        if (prefs == null && busy) const LinearProgressIndicator(),
        if (prefs != null) ...[
          label('Activity inbox', size: 24),
          toggle(
            'Allow notifications',
            'Turning this off keeps messages in your conversations.',
            enabled,
            (value) => save({'action': 'master', 'enabled': value}),
          ),
          const Divider(),
          for (final (key, title, detail) in const [
            ('messages', 'Messages', 'Text, songs and playlists'),
            ('parties', 'Listening invitations', 'Invites to live sessions'),
            ('social', 'Followers', 'New followers and requests'),
            ('discussion', 'Discussion', 'Likes and replies to comments'),
          ])
            toggle(
              title,
              detail,
              enabled && !(prefs!['muted'] as List).contains(key),
              enabled
                  ? (value) => save({
                      'action': 'toggle',
                      'category': key,
                      'enabled': value,
                    })
                  : null,
            ),
          space(16),
          label('This device', size: 22),
          toggle(
            'iPhone push alerts',
            !CommunityPush.supported
                ? 'Available in the iOS app.'
                : !ready
                ? 'The server hasn’t been configured for Apple push.'
                : 'Only shows “You have new activity.”',
            registered,
            registered || CommunityPush.supported && enabled && ready
                ? (v) => save({'action': v ? 'register' : 'disable'})
                : null,
          ),
          featureRow(
            'Download alerts',
            art: badge(Icons.download_outlined),
            tap: () => context.push('/devices'),
          ),
        ],
      ],
    ], tint: const Color(0xff392a4c));
  }
}

/// Lightweight badge totals also cover conversations with alerts muted.
class MessageButton extends ConsumerStatefulWidget {
  const MessageButton({super.key});
  @override
  ConsumerState<MessageButton> createState() => _MessageButtonState();
}

class _MessageButtonState extends ConsumerState<MessageButton> {
  Timer? timer;
  int count = 0;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    if (ref.read(accountProvider)?.signedIn == true) {
      unawaited(refresh());
      timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (ModalRoute.of(context)?.isCurrent == true &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          unawaited(refresh());
        }
      });
    }
  }

  Future<void> refresh() async {
    if (!mounted || busy) return;
    final account = ref.read(accountProvider);
    if (account?.userId == null) return;
    busy = true;
    try {
      final data = await account!.api.call(
        'account/social?view=settings',
        owner: account.userId,
      );
      final n =
          (data['messagesUnread'] as int? ?? 0) +
          (data['otherUnread'] as int? ?? 0);
      if (mounted && count != n) setState(() => count = n);
    } catch (_) {
      /* A failed refresh leaves the last known badge in place. */
    } finally {
      busy = false;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Messages',
    onPressed: () async {
      await context.push('/home/messages');
      await refresh();
    },
    icon: Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      child: const Icon(Icons.chat_bubble_outline_rounded, size: 21),
    ),
  );
}
