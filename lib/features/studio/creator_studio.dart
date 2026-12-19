import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../account/account.dart';
import '../account/api.dart';
import 'clip_api.dart';
import 'clip_page.dart';

class CreatorStudio extends ConsumerWidget {
  const CreatorStudio({super.key, this.id, this.report});
  final int? id, report;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider);
    if (account == null || !account.signedIn) {
      return FeaturePage('Creator studio', [
        space(32),
        const Icon(Icons.graphic_eq, size: 72, color: accent),
        space(24),
        label('Make your first clip', size: 24, center: true),
        space(12),
        caption(
          'Sign in to save drafts, publish clips and listen to other creators.',
          center: true,
        ),
        space(24),
        primary('Sign in', () => context.push('/login')),
        space(12),
        primary(
          'Try the sample editor',
          () => context.push('/record'),
          secondary: true,
        ),
      ]);
    }
    final api = ClipApi(account);
    if (id != null) {
      return ClipPage(
        api,
        id!,
        key: ValueKey('${api.owner}/$id/$report'),
        report: report,
      );
    }
    return _StudioLibrary(api, key: ValueKey(api.owner));
  }
}

class _StudioLibrary extends StatefulWidget {
  const _StudioLibrary(this.api, {super.key});
  final ClipApi api;
  @override
  State<_StudioLibrary> createState() => _StudioLibraryState();
}

class _StudioLibraryState extends State<_StudioLibrary> {
  static const views = ['mine', 'feed', 'reports'];
  int tab = 0, serial = 0;
  bool admin = false, community = false, loading = false, more = false;
  String? error;
  List<Json> rows = [];
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load({int? selection, bool append = false}) async {
    final token = ++serial;
    setState(() {
      loading = true;
      error = null;
      if (selection != null) {
        tab = selection;
        rows = [];
        more = false;
      }
    });
    try {
      final data = await widget.api.list(
        views[tab],
        before: append ? rows.last[tab == 2 ? 'report' : 'id'] : null,
      );
      if (!mounted || token != serial) return;
      final next = (data['rows'] as List).cast<Json>();
      setState(() {
        rows = append ? [...rows, ...next] : next;
        more = data['more'] == true;
        admin = data['admin'] == true;
        community = data['community'] == true;
      });
    } catch (e) {
      if (mounted && token == serial) {
        setState(() {
          error = clipError(e);
          rows = [];
          more = false;
          if (tab == 2) {
            tab = 0;
            admin = false;
          }
        });
      }
    } finally {
      if (mounted && token == serial) setState(() => loading = false);
    }
  }

  // The recorder replaces itself with the editor. Its original push
  // future may never resolve, so refresh when the library becomes visible.
  bool? wasCurrent;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) == true;
    if (wasCurrent == false && current) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && wasCurrent == true) unawaited(load());
      });
    }
    wasCurrent = current;
  }

  void open(String route) => context.push(route);

  @override
  Widget build(BuildContext context) {
    final drafts = rows.where((v) => v['state'] == 'draft').length;
    return FeaturePage(
      'Creator studio',
      [
        pills(
          ['My clips', 'Community', if (admin) 'Reports'],
          tab,
          (i) => load(selection: i),
        ),
        space(20),
        if (loading) const LinearProgressIndicator(),
        if (error != null) ...[
          caption(error!),
          TextButton(onPressed: load, child: const Text('Try again')),
        ] else if (!loading && rows.isEmpty) ...[
          space(18),
          Container(
            height: 178,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff553969), Color(0xff2c213a)],
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: const Offset(-48, 7),
                  child: Transform.rotate(angle: -.28, child: sleeve(2, 106)),
                ),
                Transform.translate(
                  offset: const Offset(48, 7),
                  child: Transform.rotate(angle: .28, child: sleeve(5, 106)),
                ),
                sleeve(3, 124),
              ],
            ),
          ),
          space(30),
          label(
            [
              'Make your first clip',
              'Find your next listen',
              'All caught up',
            ][tab],
            center: true,
            size: 24,
          ),
          space(12),
          caption(
            tab == 0
                ? 'Record a take or choose a file. Drafts stay private until you decide to share them.'
                : tab == 1
                ? community
                      ? 'Clips shared with you will appear here.'
                      : 'Create a community profile to listen and share.'
                : 'There are no open clip reports.',
            center: true,
          ),
          if (tab == 1 && !community) ...[
            space(18),
            primary(
              'Community profile',
              () => open('/community/settings'),
              secondary: true,
            ),
          ],
        ] else if (rows.isNotEmpty) ...[
          label(
            tab == 0
                ? 'Your recordings'
                : tab == 1
                ? 'Shared with you'
                : 'Reported clips',
            size: 22,
          ),
          if (tab == 0 && drafts > 0) ...[
            space(8),
            caption('Drafts are visible only to you.'),
          ],
          space(10),
          for (final c in rows)
            featureRow(
              c['title'],
              art: sleeve(c['art'], 46),
              detail: [
                if (tab == 2) c['reason'],
                if (tab != 0) '@${c['handle']}',
                c['kind'] == 'video' ? 'Video' : 'Audio',
                clipTime(c['durationMs']),
                if (tab == 0)
                  c['state'] == 'draft' ? 'Draft' : audiences[c['audience']],
              ].join(' · '),
              tap: () => open(
                '/studio/${c['id']}${tab == 2 ? "?report=${c['report']}" : ""}',
              ),
            ),
          if (more)
            TextButton(
              onPressed: loading ? null : () => load(append: true),
              child: const Text('Show more'),
            ),
        ],
      ],
      tint: const Color(0xff38294a),
      trailing: action('Refresh', Icons.refresh_rounded, load),
      fallback: '/settings',
      bottom: tab == 0
          ? primary('Record or import', () => open('/record'))
          : null,
    );
  }
}
