import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import 'account.dart';
import 'api.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key, required this.create});
  final bool create;
  @override
  ConsumerState<SignInPage> createState() => _SignInState();
}

class _SignInState extends ConsumerState<SignInPage> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  bool sending = false, hide = true;
  String? error;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (sending) return;
    final create = widget.create, addr = email.text.trim();
    FocusScope.of(context).unfocus();
    String? issue;
    if (create && name.text.trim().isEmpty) {
      issue = 'Enter a display name.';
    } else if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(addr)) {
      issue = 'Enter a valid email address.';
    } else if (password.text.length < (create ? 8 : 1)) {
      issue = create ? 'Use at least 8 characters.' : 'Enter your password.';
    }
    if (issue != null) {
      setState(() => error = issue);
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await ref
          .read(accountProvider)!
          .authenticate(
            addr,
            password.text,
            name: create ? name.text.trim() : null,
          );
    } catch (e) {
      if (mounted) {
        setState(() {
          sending = false;
          error = switch (e) {
            ApiFailure(status: 400 || 401 || 409) =>
              create
                  ? 'Couldn’t create your account. Check your details or sign in.'
                  : 'Check your email and password.',
            ApiFailure(status: 429) => 'Please wait before trying again.',
            _ =>
              'Can’t reach your account. Check the connection and try again.',
          };
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final create = widget.create;
    return PopScope(
      canPop: !sending,
      child: FeaturePage(
        create ? 'Create account' : 'Sign in',
        [
          space(24),
          const Align(
            alignment: Alignment.centerLeft,
            child: Icon(Icons.graphic_eq_rounded, size: 54, color: accent),
          ),
          space(18),
          label(create ? 'Make Sidewave yours' : 'Welcome back', size: 30),
          space(12),
          caption(
            create
                ? 'Sync your library across devices. Your guest library stays separate.'
                : 'Bring back your saved music, podcasts and playlists.',
          ),
          space(24),
          AutofillGroup(
            child: Column(
              children: [
                if (create) ...[
                  TextField(
                    controller: name,
                    enabled: !sending,
                    maxLength: 32,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.nickname],
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      counterText: '',
                    ),
                  ),
                  space(16),
                ],
                TextField(
                  controller: email,
                  enabled: !sending,
                  autocorrect: false,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email address'),
                ),
                space(16),
                TextField(
                  controller: password,
                  enabled: !sending,
                  autocorrect: false,
                  enableSuggestions: false,
                  obscureText: hide,
                  onSubmitted: (_) => submit(),
                  autofillHints: [
                    create ? AutofillHints.newPassword : AutofillHints.password,
                  ],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    helperText: create ? 'At least 8 characters' : null,
                    suffixIcon: IconButton(
                      tooltip: hide ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => hide = !hide),
                      icon: Icon(
                        hide
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (error != null) ...[
            space(14),
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: const TextStyle(color: Color(0xffffb4ab)),
              ),
            ),
          ],
          space(26),
          primary(
            sending
                ? 'Connecting…'
                : create
                ? 'Create account'
                : 'Sign in',
            sending ? null : submit,
          ),
          if (!create)
            TextButton(
              onPressed: sending
                  ? null
                  : () => context.push('/recover', extra: email.text.trim()),
              child: const Text('Forgot password?'),
            ),
          TextButton(
            onPressed: sending
                ? null
                : () => context.replace(create ? '/login' : '/register'),
            child: Text(
              create ? 'Already a member? Sign in' : 'Create an account',
            ),
          ),
        ],
        fallback: '/welcome',
        tint: const Color(0xff3c284b),
      ),
    );
  }
}

class AccountPanel extends ConsumerWidget {
  const AccountPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    if (account == null) return const SizedBox.shrink();
    if (!account.signedIn) {
      return ListTile(
        leading: const Icon(Icons.cloud_outlined),
        title: const Text('Sign in or create an account'),
        subtitle: Text(
          account.message.isEmpty
              ? 'Sync your library across devices'
              : account.message,
        ),
        onTap: () => context.push('/login'),
      );
    }
    return ListenableBuilder(
      listenable: account,
      builder: (context, _) {
        final state = account.status;
        final expired = state == SyncState.expired;
        final status = switch (state) {
          SyncState.ready =>
            account.revision == 0
                ? 'Connected · Your library is empty'
                : 'Saved to your account',
          SyncState.pending || SyncState.saving => 'Saving changes…',
          SyncState.loading => 'Updating account…',
          _ => account.message,
        };
        return Card(
          color: panel,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cloud_outlined, color: accent),

                    const SizedBox(width: 12),
                    Expanded(child: label(account.email!, size: 16)),
                  ],
                ),
                space(10),
                Semantics(liveRegion: true, child: caption(status)),
                space(6),
                Wrap(
                  children: [
                    if (state == SyncState.failed && account.dirty)
                      TextButton(
                        onPressed: account.sync,
                        child: const Text('Retry sync'),
                      ),
                    if (!account.busy && !expired && !account.dirty)
                      TextButton(
                        onPressed: account.reload,
                        child: const Text('Refresh from account'),
                      ),
                    if ((state == SyncState.failed ||
                            state == SyncState.conflict) &&
                        account.dirty)
                      TextButton(
                        onPressed: () async {
                          final action = await choose(
                            context,
                            'Use the account copy?',
                            [
                              'Keep editing locally',
                              'Discard unsynced changes',
                            ],
                          );
                          if (action == 1 && context.mounted) {
                            await account.reload();
                          }
                        },
                        child: const Text('Use account copy'),
                      ),
                    if (expired)
                      TextButton(
                        onPressed: () async {
                          final action = await choose(
                            context,
                            'The session ended',
                            ['Stay here', 'Discard local edits and sign out'],
                          );
                          if (action == 1 && context.mounted) {
                            await account.signOut(discard: true);
                          }
                        },
                        child: const Text('End session'),
                      )
                    else
                      TextButton(
                        onPressed: account.dirty || account.busy
                            ? null
                            : () => account.signOut(),
                        child: const Text('Sign out'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
