import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../account/screens.dart';
import '../account/account.dart';
import 'local_profile.dart';
import '../player/player_preferences.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key, this.firstRun = false});

  final bool firstRun;

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: ref.read(localProfileProvider).displayName,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    ref.read(localProfileProvider.notifier).update(displayName: _name.text);
    if (widget.firstRun) {
      context.go('/setup');
    } else {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/settings');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstRun ? 'Create your profile' : 'Edit profile'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.sizeOf(context).height > 700 ? 72 : 20,
            20,
            24,
          ),
          children: [
            const CircleAvatar(
              radius: 42,
              backgroundColor: SidewaveColors.panel,
              foregroundColor: SidewaveColors.highlight,
              child: Icon(Icons.person_outline_rounded, size: 35),
            ),
            const SizedBox(height: 24),
            Text(
              widget.firstRun
                  ? 'What should we call you?'
                  : 'Your display name',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 7),
            Text(
              (ref.watch(accountProvider)?.signedIn ?? false)
                  ? 'Your profile syncs across your devices.'
                  : 'Your profile is saved on this device.',
              style: const TextStyle(color: SidewaveColors.muted),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _name,
              maxLength: 32,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Display name',
                hintText: 'Enter a name',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a display name.'
                  : null,
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _save,
              child: Text(widget.firstRun ? 'Continue' : 'Save profile'),
            ),
            if (widget.firstRun)
              TextButton(
                onPressed: () {
                  ref
                      .read(localProfileProvider.notifier)
                      .update(displayName: '');
                  context.go('/setup');
                },
                child: const Text('Continue as guest'),
              ),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(localProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: SidewaveColors.panel,
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: const CircleAvatar(
                backgroundColor: SidewaveColors.highlight,
                foregroundColor: SidewaveColors.ink,
                child: Icon(Icons.person_outline_rounded),
              ),
              title: Text(
                profile.displayName.isEmpty ? 'Guest' : profile.displayName,
              ),
              subtitle: const Text('Edit profile'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/profile'),
            ),
          ),
          const SizedBox(height: 12),
          const AccountPanel(),
          if (ref.watch(accountProvider)?.signedIn == true)
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Account and privacy'),
              subtitle: const Text('Export your data or delete your account'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/privacy'),
            ),
          if (ref.watch(accountProvider)?.signedIn == true)
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Community profile'),
              subtitle: const Text(
                'Your handle, privacy and blocked listeners',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/community/settings'),
            ),
          if (ref.watch(accountProvider)?.signedIn != true)
            ListTile(
              leading: const Icon(Icons.person_add_outlined),
              title: const Text('Create account'),
              onTap: () => context.push('/signup'),
            ),
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Listening preferences'),
            subtitle: const Text('Manage your favorite artists and shows'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/setup'),
          ),
          ListTile(
            leading: const Icon(Icons.feedback_outlined),
            title: const Text('Send feedback'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/feedback'),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.animation_rounded),
            title: const Text('Reduce motion'),
            subtitle: const Text('Limit setup and player animations'),
            value: profile.reduceMotion,
            onChanged: (value) => ref
                .read(localProfileProvider.notifier)
                .update(reduceMotion: value),
          ),
          if (nativeIOS)
            SwitchListTile(
              secondary: const Icon(Icons.vibration),
              title: const Text('Player haptics'),
              subtitle: const Text('Feel a tap when you use player controls'),
              value: ref.watch(
                playerPreferencesProvider.select((p) => p.haptics),
              ),
              onChanged: (value) {
                ref
                    .read(playerPreferencesProvider.notifier)
                    .change(haptics: value);
                if (value) playerFeedback(ref);
              },
            ),
          for (final (name, icon, path) in [
            ('Membership', Icons.workspace_premium_outlined, 'membership'),
            ('Notifications', Icons.notifications_outlined, 'notifications'),
            ('Downloads', Icons.download_outlined, 'downloads'),
            ('Listening activity', Icons.bar_chart, 'activity'),
            ('Weekly goal', Icons.track_changes, 'goal'),
            ('Home Screen widget', Icons.widgets_outlined, 'widgets'),
            ('Artist stories', Icons.auto_stories_outlined, 'story'),
            ('Live session', Icons.ondemand_video, 'video'),
            if (ref.watch(accountProvider)?.signedIn == true)
              ('Creator studio', Icons.graphic_eq_rounded, 'studio'),
            ('Record a clip', Icons.mic_none, 'record'),
            ('Scan a code', Icons.qr_code_scanner, 'scan'),
            ('Ask Sidewave', Icons.auto_awesome_outlined, 'ask'),
            ('Concert calendar', Icons.calendar_month_outlined, 'calendar'),
            ('Listening devices', Icons.devices, 'devices'),
            ('Listen together', Icons.groups_outlined, 'session'),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(name),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/$path'),
            ),
        ],
      ),
    );
  }
}
