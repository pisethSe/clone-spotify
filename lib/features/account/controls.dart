import '../spoken/copies.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../together/downloads.dart';
import 'account.dart';
import 'api.dart';
import 'file_native.dart' if (dart.library.js_interop) 'file_web.dart';

const _tint = Color(0xff412856), _danger = Color(0xffffb4ac);
String _issue(Object e) =>
    e is ApiFailure ? e.message : 'Check your connection and try again.';
Widget _status(String message, {bool error = true}) => Padding(
  padding: const EdgeInsets.only(top: 14),
  child: Semantics(
    liveRegion: true,
    child: label(message, color: error ? _danger : accent, size: 15),
  ),
);
Widget _hero(
  IconData icon,
  String title,
  String detail, {
  bool warning = false,
}) => Container(
  padding: const EdgeInsets.all(21),
  margin: const EdgeInsets.only(bottom: 20),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(22),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: warning
          ? const [Color(0xff623240), Color(0xff33212e)]
          : const [Color(0xff694989), Color(0xff38244d)],
    ),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 34, color: warning ? _danger : accent),
      space(15),
      label(title, size: 25),
      space(8),
      label(
        detail,
        weight: FontWeight.w400,
        size: 15,
        color: const Color(0xffefe4fa),
      ),
    ],
  ),
);
Widget _password(
  TextEditingController input,
  bool hidden,
  VoidCallback toggle,
  bool busy, {
  bool reset = false,
}) => TextField(
  controller: input,
  enabled: !busy,
  obscureText: hidden,
  autocorrect: false,
  enableSuggestions: false,
  autofillHints: [reset ? AutofillHints.newPassword : AutofillHints.password],
  decoration: InputDecoration(
    labelText: reset ? 'New password' : 'Current password',
    suffixIcon: action(
      hidden ? 'Show password' : 'Hide password',
      hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      toggle,
    ),
  ),
);

class RecoveryPage extends ConsumerStatefulWidget {
  const RecoveryPage({super.key, this.email = ''});
  final String email;
  @override
  ConsumerState<RecoveryPage> createState() => _RecoveryState();
}

class _RecoveryState extends ConsumerState<RecoveryPage> {
  late final email = TextEditingController(text: widget.email);
  final code = TextEditingController(), password = TextEditingController();
  int step = 0;
  bool busy = false, hidden = true;
  String? issue;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({bool resend = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final address = email.text.trim();
    final digits = code.text.trim().toUpperCase();
    final reset = step == 1 && !resend;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
      setState(() => issue = 'Enter a valid email address.');
      return;
    }
    if (reset && !RegExp(r'^[0-9A-F]{12}$').hasMatch(digits)) {
      setState(() => issue = 'Enter the 12-character code from your email.');
      return;
    }
    if (reset &&
        (password.text.length < 8 || utf8.encode(password.text).length > 72)) {
      setState(
        () => issue = 'Use at least 8 characters and no more than 72 bytes.',
      );
      return;
    }
    setState(() {
      busy = true;
      issue = null;
    });
    try {
      final api = ref.read(accountProvider)?.api;
      if (api == null) {
        throw const ApiFailure(503, 'Account service unavailable.');
      }
      await api.call(
        'account/recovery',
        data: {
          'action': reset ? 'reset' : 'request',
          'email': address,
          if (reset) ...{'code': digits, 'password': password.text},
        },
      );
      if (!mounted) return;
      if (resend) {
        notice(context, 'If eligible, a new code will arrive by email.');
      }
      if (reset) {
        password.clear();
        code.clear();
      }
      setState(() => step = reset ? 2 : 1);
    } catch (e) {
      if (mounted) setState(() => issue = _issue(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FeaturePage(
    'Reset password',
    [
      if (step == 0) ...[
        _hero(
          Icons.lock_reset_rounded,
          'Back to your music',
          'Enter the email address you used to sign up for Sidewave.',
        ),
        TextField(
          controller: email,
          enabled: !busy,
          autocorrect: false,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Email address'),
          onSubmitted: (_) => submit(),
        ),
      ] else if (step == 1) ...[
        _hero(
          Icons.mark_email_read_outlined,
          'Check your email',
          'If ${email.text.trim()} has an account, we’ll send a code. It expires in 15 minutes.',
        ),
        TextField(
          controller: code,
          enabled: !busy,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          autofillHints: const [AutofillHints.oneTimeCode],
          decoration: const InputDecoration(
            labelText: 'Email code',
            hintText: '12 characters',
          ),
        ),
        space(16),
        _password(
          password,
          hidden,
          () => setState(() => hidden = !hidden),
          busy,
          reset: true,
        ),
        space(10),
        caption(
          'Use at least 8 characters. Resetting signs you out on all devices.',
        ),
      ] else ...[
        _hero(
          Icons.check_circle_outline_rounded,
          'Password updated',
          'Your other sessions have ended. Sign in with your new password to continue.',
        ),
      ],
      if (issue != null) _status(issue!),
      space(22),
      primary(
        busy
            ? 'Please wait…'
            : ['Send code', 'Update password', 'Sign in'][step],
        busy ? null : () => step == 2 ? context.go('/login') : submit(),
      ),
      if (step == 1) ...[
        space(6),
        TextButton(
          onPressed: busy ? null : () => submit(resend: true),
          child: const Text('Resend code'),
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  step = 0;
                  code.clear();
                  password.clear();
                  issue = null;
                }),
          child: const Text('Use another email'),
        ),
        caption(
          'Check your spam folder and wait a minute before requesting another code.',
          center: true,
        ),
      ],
    ],
    tint: _tint,
    fallback: '/login',
  );
}

class PrivacyPage extends ConsumerStatefulWidget {
  const PrivacyPage(this.view, {super.key});
  final String view;
  @override
  ConsumerState<PrivacyPage> createState() => _PrivacyState();
}

class _PrivacyState extends ConsumerState<PrivacyPage> {
  final password = TextEditingController(),
      confirmation = TextEditingController();
  late final account = ref.read(accountProvider)!;
  bool busy = false, hidden = true, success = false;
  String? message;
  List<Json> clips = [];
  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void warn(String value) {
    setState(() {
      success = false;
      message = value;
    });
  }

  Future<void> export([Json? clip]) async {
    if (busy) return;
    if (password.text.isEmpty) {
      warn('Enter your current password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (account.busy) {
        throw const ApiFailure(409, 'Wait for your library to finish saving.');
      }
      if (account.dirty) await account.sync();
      if (account.dirty) {
        throw const ApiFailure(
          409,
          'Resolve unsaved changes in Settings before exporting.',
        );
      }
      final payload = await account.api.call(
        'account/privacy',
        owner: account.userId,
        data: {
          'action': clip == null ? 'export' : 'media',
          'password': password.text,
          if (clip != null) 'id': clip['id'],
        },
      );
      if (!mounted) return;
      password.clear();
      hidden = true;
      final bool saved;
      if (clip == null) {
        clips = (payload['clips'] as List)
            .cast<Json>()
            .where((item) => item['available'] == true)
            .toList();
        final bytes = Uint8List.fromList(
          utf8.encode(const JsonEncoder.withIndent('  ').convert(payload)),
        );
        saved = await saveCopy('Sidewave-data.json', 'application/json', bytes);
      } else {
        final ext = payload['mime'] == 'video/mp4' ? 'mp4' : 'mp3';
        saved = await saveCopy(
          'Sidewave-clip-${clip['id']}.$ext',
          payload['mime'],
          payload['bytes'],
        );
      }
      if (mounted) {
        setState(() {
          success = true;
          message = saved
              ? (kIsWeb
                    ? 'Your file is ready. Check Downloads.'
                    : 'Your file was shared.')
              : 'Export canceled.';
        });
      }
    } catch (e) {
      if (mounted) warn(_issue(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove() async {
    if (busy || confirmation.text != 'DELETE' || password.text.isEmpty) return;
    FocusScope.of(context).unfocus();
    final approved = await choose(
      context,
      'Permanently delete this account?',
      ['Keep my account', 'Delete permanently'],
      icons: [Icons.arrow_back_rounded, Icons.delete_forever_outlined],
    );
    if (!mounted || approved != 1) return;
    final downloads = ref.read(downloadsProvider);
    final copies = ref.read(copiesProvider.notifier);
    if (downloads.busy || ref.read(copyingProvider) != null) {
      warn('Wait for downloads to finish.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await account.deleteAccount(password.text, confirmation.text, () async {
        final a = await downloads.clearAfterDeletion();
        final b = await copies.clear();
        return a && b;
      });
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        warn(_issue(e));
      }
    }
  }

  List<Widget> get overview => [
    _hero(Icons.shield_outlined, 'Your account', account.email ?? ''),
    featureRow(
      'Export your data',
      detail: 'Save a copy of your library and activity',
      art: badge(Icons.download_outlined),
      tap: () => context.push('/privacy/export'),
    ),
    featureRow(
      'Membership',
      detail: 'Review plans and billing',
      art: badge(Icons.workspace_premium_outlined),
      tap: () => context.push('/membership'),
    ),
    featureRow(
      'Listening devices',
      detail: 'Manage downloads and alerts',
      art: badge(Icons.devices_outlined),
      tap: () => context.push('/devices'),
    ),
    space(18),
    const Divider(),
    space(8),
    featureRow(
      'Delete account',
      detail: 'Permanently remove your Sidewave data',
      art: const Icon(Icons.delete_forever_outlined, color: _danger),
      tap: () => context.push('/privacy/delete'),
    ),
  ];
  List<Widget> get exportPage => [
    _hero(
      Icons.file_download_outlined,
      'Save your data',
      'Your JSON file includes your profile, library, activity, sent messages, memberships and device records.',
    ),
    caption(
      'Creator audio and video are separate files. Available recordings appear below after export. Keep your copy private.',
    ),
    space(18),
    _password(password, hidden, () => setState(() => hidden = !hidden), busy),
    if (message != null) _status(message!, error: !success),
    space(18),
    primary(
      busy ? 'Preparing file…' : 'Export JSON',
      busy ? null : () => export(),
    ),
    if (clips.isNotEmpty) ...[
      space(26),
      label('Your recordings', size: 22),
      space(8),
      caption('Enter your password above for each file.'),
      for (final clip in clips)
        featureRow(
          clip['title'],
          detail: clip['kind'] == 'audio' ? 'Audio · MP3' : 'Video · MP4',
          art: badge(Icons.download_rounded),
          tap: () => export(clip),
        ),
    ],
  ];
  List<Widget> get deletion => [
    _hero(
      Icons.delete_forever_outlined,
      'Before you delete',
      'This permanently deletes ${account.email ?? 'your account'} and signs you out everywhere.',
      warning: true,
    ),
    label('What you’ll lose', size: 20),
    space(8),
    caption(
      'Your profile, library, shared playlists you own, messages, posts, recordings and device registrations will be removed. Older copies may remain until backups are removed.',
    ),
    space(14),
    label('Apple billing is separate', size: 18),
    space(6),
    caption(
      'Cancel an active Apple subscription in Membership before deleting. Deleting Sidewave does not cancel Apple billing.',
    ),
    TextButton(
      onPressed: busy ? null : () => context.push('/membership'),
      child: const Text('Review membership'),
    ),
    TextButton(
      onPressed: busy ? null : () => context.push('/privacy/export'),
      child: const Text('Export my data first'),
    ),
    space(10),
    _password(password, hidden, () => setState(() => hidden = !hidden), busy),
    space(16),
    TextField(
      controller: confirmation,
      enabled: !busy,
      autocorrect: false,
      enableSuggestions: false,
      decoration: const InputDecoration(labelText: 'Type DELETE to confirm'),
    ),
    if (message != null) _status(message!),
    space(18),
    ListenableBuilder(
      listenable: Listenable.merge([confirmation, password]),
      builder: (_, _) => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _danger,
          foregroundColor: const Color(0xff481c24),
          minimumSize: const Size.fromHeight(52),
        ),
        onPressed:
            confirmation.text == 'DELETE' && password.text.isNotEmpty && !busy
            ? remove
            : null,
        child: Text(busy ? 'Deleting…' : 'Delete account'),
      ),
    ),
    space(10),
    primary(
      'Keep my account',
      busy ? null : () => back(context, '/privacy'),
      secondary: true,
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final deleting = widget.view == 'privacy/delete',
        copy = widget.view == 'privacy/export';
    return PopScope(
      canPop: !busy,
      child: FeaturePage(
        deleting
            ? 'Delete account'
            : copy
            ? 'Export your data'
            : 'Account and privacy',
        deleting
            ? deletion
            : copy
            ? exportPage
            : overview,
        tint: deleting ? const Color(0xff492433) : _tint,
        onBack: () {
          if (!busy) back(context, deleting || copy ? '/privacy' : '/settings');
        },
      ),
    );
  }
}

class DeletedPage extends StatelessWidget {
  const DeletedPage({super.key, required this.cleanup});
  final bool cleanup;
  @override
  Widget build(BuildContext context) => FeaturePage(
    'Account deleted',
    [
      _hero(
        Icons.check_circle_outline,
        'Your account is gone',
        'Your Sidewave account and active sessions have been removed.',
      ),
      if (cleanup)
        _status(
          'Some saved files could not be removed. Clear Sidewave storage on this device.',
        ),
      space(16),
      primary('Continue as guest', () => context.go('/')),
    ],
    fallback: '/',
    tint: _tint,
  );
}
