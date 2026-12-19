import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../studio/clip_player.dart';
import 'membership.dart';

const _gold = Color(0xfff0da8a);

class MembershipPage extends ConsumerStatefulWidget {
  const MembershipPage(this.view, {super.key});
  final String view;
  @override
  ConsumerState<MembershipPage> createState() => _MembershipPageState();
}

class _MembershipPageState extends ConsumerState<MembershipPage> {
  late final m = ref.read(membershipProvider)!;
  final handle = TextEditingController();
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !m.busy) m.refresh();
    });
  }

  @override
  void dispose() {
    handle.dispose();
    scroll.dispose();
    super.dispose();
  }

  void open(String route) => context.push('/$route');
  String date(dynamic iso) {
    final parsed = DateTime.tryParse(iso?.toString() ?? '');
    return parsed == null
        ? ''
        : MaterialLocalizations.of(context).formatMediumDate(parsed.toLocal());
  }

  String get summary {
    final end = date(m.state?['until']);
    return switch (m.status) {
      'grace' => 'Billing issue · Access through $end',
      'ending' => 'Renewal off · Access through $end',
      'shared' => 'Shared by @${m.pair?['handle']} · Through $end',
      'active' =>
        m.state?['renews'] == true ? 'Renews $end' : 'Access through $end',
      'revoked' => 'Your previous plan was revoked.',
      'expired' => 'Your previous plan ended $end.',
      _ => 'No monthly payment',
    };
  }

  void top() {
    if (mounted && scroll.hasClients) {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> buy(String name) async {
    if (m.busy) return;
    final done = await m.purchase(name);
    if (!mounted) return;
    if (done) {
      context.pushReplacement('/confirmed');
    } else {
      top();
    }
  }

  Future<void> change(String action, {String? user}) async {
    if (m.busy) return;
    if (await m.change(action, handle: user)) handle.clear();
    top();
  }

  Future<void> confirm(String title, String command, {String? user}) async {
    final result = await choose(context, title, ['Confirm', 'Keep as is']);
    if (result == 0 && mounted) await change(command, user: user);
  }

  Widget button(String text, VoidCallback? tap, {bool secondary = false}) =>
      primary(text, m.busy ? null : tap, secondary: secondary);
  Widget card(List<Widget> content, {bool hero = false}) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: hero ? null : panel,
      borderRadius: BorderRadius.circular(22),
      gradient: hero
          ? const LinearGradient(
              colors: [Color(0xff674583), Color(0xff3d2b54)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      border: Border.all(color: hero ? const Color(0x55ffffff) : tonal),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: content,
    ),
  );
  Widget covers() => SizedBox(
    height: 122,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final (i, art) in [1, 6, 3].indexed)
          Transform.translate(
            offset: Offset([-51.0, 51.0, 0.0][i], i == 2 ? -3 : 6),
            child: Transform.rotate(
              angle: [-.22, .22, 0.0][i],
              child: sleeve(art, i == 2 ? 101 : 86),
            ),
          ),
      ],
    ),
  );
  List<Widget> get members {
    final pair = m.pair;
    if (pair == null) {
      if (m.plan != 'Duo') return [];
      return [
        card([
          label('Invite a listener', size: 20),
          space(6),
          caption(
            'Each listener keeps their own library. Both of you need a community profile.',
          ),
          space(14),
          TextField(
            controller: handle,
            enabled: !m.busy,
            autocorrect: false,
            decoration: const InputDecoration(
              prefixText: '@',
              hintText: 'Community handle',
            ),
          ),
          space(12),
          button(
            'Send invitation',
            () => change(
              'invite',
              user: handle.text
                  .trim()
                  .replaceFirst(RegExp('^@'), '')
                  .toLowerCase(),
            ),
          ),
          TextButton(
            onPressed: () => open('community/settings'),
            child: const Text('Community profile'),
          ),
        ]),
      ];
    }
    final user = pair['handle'] as String,
        host = pair['host'] == true,
        accepted = pair['accepted'] == true;
    final remove = host
        ? (accepted ? 'Remove listener' : 'Withdraw invitation')
        : (accepted ? 'Leave Duo' : 'Decline invitation');
    return [
      card([
        label(
          host
              ? 'Second listener'
              : accepted
              ? 'Your Duo host'
              : 'Duo invitation',
          size: 20,
        ),
        featureRow(
          '@$user',
          art: badge(Icons.people_alt_outlined),
          detail: accepted
              ? 'Sharing Plus'
              : host
              ? 'Invitation sent'
              : 'Join at no cost',
        ),
        if (!host && !accepted) ...[
          button('Accept invitation', () => change('accept', user: user)),
          space(10),
        ],
        button(
          remove,
          () => confirm('$remove · @$user?', 'leave', user: user),
          secondary: true,
        ),
      ]),
    ];
  }

  List<Widget> get membership => [
    card([
      label('YOUR PLAN', color: _gold, size: 12),
      space(6),
      label(m.plan, size: 36),
      space(3),
      label(summary, size: 15, weight: FontWeight.w500),
      if (m.status == 'grace') ...[
        space(8),
        caption('Update your payment method with Apple to keep listening.'),
      ],
      space(19),
      button(
        m.access ? 'Listen to Plus' : 'Compare plans',
        () => open(m.access ? 'plus' : 'plans'),
      ),
    ], hero: true),
    ...members,
    if (m.access && m.status != 'shared') ...[
      featureRow(
        'Change plan',
        detail: 'Compare monthly options',
        art: badge(Icons.layers_outlined),
        tap: () => open('plans'),
      ),
      if (m.apple)
        featureRow(
          'Manage with Apple',
          detail: 'Change or cancel renewal',
          art: badge(Icons.open_in_new),
          tap: () async {
            await m.manage();
            top();
          },
        ),
      if (m.demo) ...[
        space(16),
        label('Test your membership', size: 20),
        space(4),
        caption('These controls only affect this demo account.'),
        if (m.status != 'ending')
          featureRow(
            'Cancel renewal',
            detail: 'Keep access through the current term',
            tap: () => confirm('Turn off renewal?', 'cancel'),
          ),
        featureRow(
          'Renew now',
          detail: 'Add 30 days',
          tap: () => change('renew'),
        ),
        featureRow(
          'Simulate refund',
          tap: () => confirm('Refund and end access now?', 'refund'),
        ),
        featureRow(
          'Simulate expiry',
          tap: () => confirm('End this demo term now?', 'expire'),
        ),
      ],
    ] else if (!m.access)
      featureRow(
        'Explore Plus',
        detail: 'Night Garden · Members only',
        art: sleeve(3),
        tap: () => open('plus'),
      ),
    if (m.demo || m.apple) restore(),
    if ((m.state!['history'] as List).isNotEmpty) ...[
      space(20),
      label('Membership history', size: 21),
      space(8),
      for (final event in m.state!['history'])
        featureRow(
          eventName(event['kind']),
          detail:
              '${event['product'] == m.state!['products']['Duo'] ? 'Duo' : 'Individual'} · ${date(event['at'])}',
          art: badge(Icons.receipt_long_outlined),
        ),
    ],
  ];
  Widget restore() => featureRow(
    'Restore purchases',
    art: badge(Icons.restore),
    tap: () async {
      await m.restore();
      top();
    },
  );
  String eventName(String kind) {
    const names = {
      'PURCHASE': 'Plan started',
      'CANCEL': 'Renewal canceled',
      'RENEW': 'Membership renewed',
      'REFUND': 'Payment refunded',
      'EXPIRE': 'Term ended',
      'DID_RENEW': 'Membership renewed',
      'DID_CHANGE_RENEWAL_STATUS': 'Renewal changed',
      'DID_FAIL_TO_RENEW': 'Renewal failed',
      'SUBSCRIBED': 'Subscribed',
      'REVOKE': 'Access revoked',
    };
    return names[kind] ??
        kind[0] + kind.substring(1).replaceAll('_', ' ').toLowerCase();
  }

  List<Widget> get plans => [
    label('Pick your plan', size: 30),
    space(6),
    caption(
      m.demo
          ? 'Sample monthly prices. No payment method needed.'
          : 'Plus includes the members-only audio collection.',
    ),
    space(18),
    for (final name in ['Individual', 'Duo', 'Free']) plan(name),
    if (m.demo || m.apple) restore(),
  ];
  Widget plan(String name) {
    final current = m.plan == name,
        free = name == 'Free',
        price = m.price(name);
    final description = free
        ? 'Public samples and playlists'
        : name == 'Duo'
        ? 'Plus for two separate accounts'
        : 'Plus for one account';
    return card([
      Row(
        children: [
          Icon(
            name == 'Duo'
                ? Icons.people_alt_outlined
                : free
                ? Icons.headphones
                : Icons.person_outline,
            color: _gold,
          ),
          const SizedBox(width: 8),
          Expanded(child: label(name, size: 23)),
          if (current) const Icon(Icons.check_circle, color: accent),
        ],
      ),
      space(10),
      caption(description),
      space(12),
      label(
        free
            ? 'Free'
            : price == null
            ? 'Price unavailable'
            : '$price / month',
        size: 19,
      ),
      if (current) ...[
        space(10),
        label('Current plan', color: accent, size: 14),
      ] else if (m.status == 'shared') ...[
        space(10),
        caption('Leave your shared plan before switching.'),
      ] else if (free) ...[
        space(14),
        button(
          'Manage membership',
          () => context.go('/membership'),
          secondary: true,
        ),
      ] else if (price != null && (m.apple || m.demo)) ...[
        if (!m.demo) ...[
          space(8),
          caption(
            'Billed monthly by Apple. Renews automatically until canceled in Apple subscriptions.',
          ),
        ],
        space(16),
        button(
          m.demo ? 'Start $name demo' : 'Subscribe to $name',
          () => buy(name),
        ),
      ],
    ], hero: !current && !free && name == 'Individual');
  }

  List<Widget> get plus => [
    if (!m.access) covers(),
    space(12),
    label('Night Garden', size: 32, center: true),
    space(4),
    caption('Sidewave Originals · 0:16', center: true),
    space(18),
    if (m.access) ...[
      ClipPlayer(
        memberAudio: () async => (
          uri: m.api.endpoint('account/plus.wav'),
          headers: await m.api.mediaHeaders(m.owner),
        ),
        checkAccess: m.checkPlayback,
        end: 16000,
        art: 3,
        sticker: 'Plus',
      ),
      space(22),
      label('Included with ${m.plan}', center: true, color: _gold),
      space(6),
      caption(summary, center: true),
      space(20),
      button('Manage membership', () => open('membership'), secondary: true),
    ] else ...[
      const Icon(Icons.lock_outline_rounded, color: accent),
      space(10),
      caption('Join Plus to play this members-only original.', center: true),
      space(22),
      button('Compare plans', () => open('plans')),
    ],
  ];
  List<Widget> get confirmed => [
    space(20),
    covers(),
    space(8),
    const Icon(Icons.check_circle_rounded, color: _gold, size: 48),
    space(12),
    label('Welcome to Plus', size: 30, center: true),
    space(10),
    caption('Your ${m.plan} plan is active. $summary', center: true),
    space(24),
    button('Listen to Night Garden', () => open('plus')),
    space(12),
    button(
      m.plan == 'Duo' ? 'Manage Duo' : 'Manage membership',
      () => context.go('/membership'),
      secondary: true,
    ),
  ];
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: m,
    builder: (context, _) => FeaturePage(
      switch (widget.view) {
        'plans' => 'Plans',
        'plus' => 'Sidewave Plus',
        'confirmed' when m.access => 'Plan active',
        _ => 'Membership',
      },
      [
        if (m.demo || m.mode == 'Sandbox') ...[
          label(
            m.demo ? 'DEMO  ·  NO CHARGES' : 'APPLE SANDBOX  ·  TEST ONLY',
            color: _gold,
            size: 12,
            center: true,
          ),
          space(14),
        ],
        if (m.busy) ...[const LinearProgressIndicator(minHeight: 2), space(10)],
        if (m.message != null) ...[
          Semantics(
            liveRegion: true,
            child: label(m.message!, size: 15, color: accent),
          ),
          space(12),
        ],
        if (m.state == null && !m.busy) button('Try again', () => m.refresh()),
        if (m.state != null) ...[
          if (!m.demo && !m.apple) ...[
            caption(
              m.mode == 'Disabled'
                  ? 'Purchases are unavailable on this server.'
                  : 'Open Sidewave on iPhone to manage purchases.',
              center: true,
            ),
            space(14),
          ],
          ...switch (widget.view) {
            'plans' => plans,
            'plus' => plus,
            'confirmed' when m.access => confirmed,
            _ => membership,
          },
        ],
      ],
      controller: scroll,
      tint: const Color(0xff402857),
      fallback: widget.view == 'membership' ? '/home' : '/membership',
      trailing: action('Refresh membership', Icons.refresh, () {
        if (!m.busy) m.refresh(sync: true);
      }),
    ),
  );
}
