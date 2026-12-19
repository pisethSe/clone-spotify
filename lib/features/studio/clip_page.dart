import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../account/api.dart';
import 'clip_api.dart';
import 'clip_player.dart';

class ClipPage extends StatefulWidget {
  const ClipPage(this.api, this.id, {super.key, this.report});
  final ClipApi api;
  final int id;
  final int? report;
  @override
  State<ClipPage> createState() => _ClipPageState();
}

class _ClipPageState extends State<ClipPage> {
  final title = TextEditingController(),
      description = TextEditingController(),
      sticker = TextEditingController();
  Json? current;
  Json get clip => current!;
  bool get draft => clip['state'] == 'draft';
  bool get mine => clip['owner'] == widget.api.owner;
  bool community = false, busy = false;
  int step = 0, art = 3, duration = 0;
  RangeValues range = const RangeValues(0, 1);
  String audience = 'private';
  String? error;
  int get start => range.start.round();
  int get end => range.end.round();
  bool get cut => start > 0 || end < duration;
  final scroll = ScrollController();
  int get selection => audiences.keys.toList().indexOf(audience);
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    sticker.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.detail(widget.id, report: widget.report);
      if (!mounted) return;
      setState(() {
        current = result['clip'] as Json;
        community = result['community'] == true;
        title.text = draft && clip['title'] == 'Untitled clip'
            ? ''
            : clip['title'];
        description.text = clip['caption'];
        sticker.text = clip['sticker'];
        art = clip['art'];
        audience = clip['plannedAudience'] ?? clip['audience'];
        duration = clip['durationMs'];
        range = RangeValues(
          (clip['draftStart'] as int? ?? 0).toDouble(),
          (clip['draftEnd'] as int? ?? duration).toDouble(),
        );
        step = 0;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = clipError(e);
          current = null;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void leave() => back(context, '/studio');
  void move(int index) {
    if (busy) return;
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      step = index;
      error = null;
    });
  }

  Future<void> send(String action, Json fields) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.write(clip, action, fields);
      if (!mounted) return;
      if (action == 'save') {
        notice(context, 'Edits saved to your private draft.');
        leave();
        return;
      }
      if (action == 'delete' || action == 'moderate') {
        leave();
        return;
      }
      if (action == 'report') {
        notice(context, 'Report sent for review.');
        return;
      }
      setState(() => busy = false);
      await load();
      if (mounted && error == null) {
        notice(
          context,
          action == 'publish' ? 'Clip published.' : 'Audience updated.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = clipError(e);
        if (e is ApiFailure && [401, 404].contains(e.status)) current = null;
      });
      notice(context, error!);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pickAudience() async {
    if (busy) return;
    final index = await choose(
      context,
      'Who can listen?',
      audiences.values.toList(),
      selected: selection,
    );
    if (!mounted || index == null || index == selection) return;
    final value = audiences.keys.elementAt(index);
    if (value != 'private' && !community) {
      final open = await choose(
        context,
        'Sharing requires a community profile',
        ['Create profile', 'Cancel'],
      );
      if (!mounted || open != 0) return;
      await context.push('/community/settings');
      if (!mounted) return;
      try {
        final data = await widget.api.detail(widget.id);
        if (!mounted) return;
        community = data['community'] == true;
        if (!community) return;
      } catch (e) {
        if (mounted) notice(context, clipError(e));
        return;
      }
    }
    if (draft) {
      setState(() => audience = value);
      return;
    }
    if (value != 'private') {
      final confirm = await choose(
        context,
        'Share with ${audiences[value]!.toLowerCase()}?',
        ['Update audience', 'Cancel'],
      );
      if (!mounted || confirm != 0) return;
    }
    await send('audience', {'audience': value});
  }

  Future<void> publish() async {
    if (title.text.trim().isEmpty) {
      notice(context, 'Give your clip a title.');
      return;
    }
    final result = await choose(
      context,
      cut ? 'Publish and permanently trim this clip?' : 'Publish this clip?',
      ['Publish · ${audiences[audience]}', 'Keep editing'],
    );
    if (result != 0 || !mounted) return;
    await send('publish', edits());
  }

  Json edits() => {
    'title': title.text.trim().isEmpty ? 'Untitled clip' : title.text.trim(),
    'caption': description.text.trim(),
    'art': art,
    'sticker': sticker.text.trim(),
    'audience': audience,
    'startMs': start,
    'endMs': end,
  };

  Future<void> delete() async {
    final result = await choose(context, 'Permanently delete this clip?', [
      'Delete clip',
      'Cancel',
    ]);
    if (result == 0 && mounted) await send('delete', {});
  }

  Future<void> report() async {
    final result = await choose(context, 'Report clip', reports);
    if (result != null && mounted) {
      await send('report', {'reason': reports[result]});
    }
  }

  Future<void> moderate(bool remove) async {
    final result = await choose(
      context,
      remove ? 'Remove this clip for everyone?' : 'Dismiss this report?',
      [remove ? 'Remove clip' : 'Dismiss report', 'Cancel'],
    );
    if (result == 0 && mounted) {
      await send('moderate', {
        'decision': remove ? 'remove' : 'dismiss',
        'report': widget.report,
      });
    }
  }

  Widget policy() => featureRow(
    'Who can listen?',
    detail: audiences[audience],
    art: badge(
      audience == 'private' ? Icons.lock_outline : Icons.people_outline,
    ),
    tap: pickAudience,
  );
  List<Widget> trim() => [
    label('Select an excerpt', size: 21),
    space(6),
    caption('Move the handles to choose what listeners hear.'),
    RangeSlider(
      min: 0,
      max: duration.toDouble(),
      values: range,
      divisions: (duration / 100).ceil(),
      labels: RangeLabels(clipTime(start), clipTime(end)),
      onChanged: (v) {
        if (v.end - v.start >= 450) setState(() => range = v);
      },
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        label('${(start / 1000).toStringAsFixed(1)}s'),
        caption('${((end - start) / 1000).toStringAsFixed(1)}s selected'),
        label('${(end / 1000).toStringAsFixed(1)}s'),
      ],
    ),
    space(12),
    if (cut)
      TextButton(
        onPressed: () =>
            setState(() => range = RangeValues(0, duration.toDouble())),
        child: const Text('Use full recording'),
      ),
    space(12),
    caption(
      'Your recording stays private while you edit. Unselected media is removed when you publish.',
    ),
  ];
  List<Widget> style() => [
    label('Cover art', size: 20),
    space(14),
    GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 4,
      crossAxisSpacing: 9,
      mainAxisSpacing: 9,
      children: [
        for (int i = 0; i < 8; i++)
          Semantics(
            button: true,
            selected: art == i,
            label: 'Cover ${i + 1}',
            child: InkWell(
              onTap: () => setState(() => art = i),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  border: Border.all(
                    width: 2,
                    color: i == art ? accent : Colors.transparent,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FittedBox(child: sleeve(i, 72)),
              ),
            ),
          ),
      ],
    ),
    space(20),
    TextField(
      controller: sticker,
      maxLength: 28,
      decoration: const InputDecoration(
        labelText: 'Sticker',
        hintText: 'Your own words',
      ),
      onChanged: (_) => setState(() {}),
    ),
    Wrap(
      spacing: 8,
      children: [
        for (final mark in [
          'On repeat',
          'First take',
          'In the studio',
          'Live',
          'Acoustic',
          'Demo',
        ])
          ActionChip(
            label: Text(mark),
            onPressed: () => setState(() => sticker.text = mark),
          ),
      ],
    ),
  ];
  List<Widget> review() => [
    TextField(
      controller: title,
      maxLength: 60,
      decoration: const InputDecoration(
        labelText: 'Clip title',
        hintText: 'Give your clip a title',
      ),
    ),
    space(8),
    TextField(
      controller: description,
      maxLines: 2,
      maxLength: 240,
      decoration: const InputDecoration(
        labelText: 'Caption',
        hintText: 'Add a caption',
      ),
    ),
    policy(),
    space(10),
    caption(switch (audience) {
      'followers' => 'Only approved followers can play this clip.',
      'community' => 'All community members you haven’t blocked can play this clip, even if your profile is private.',
      _ => 'Only you can play this clip. You can change this later.',
    }),
  ];
  List<Widget> published() => [
    label(clip['title'], size: 26),
    space(7),
    caption(
      [
        mine ? 'You' : '@${clip['handle']}',
        clip['kind'] == 'video' ? 'Video' : 'Audio',
        clipTime(duration),
      ].join(' · '),
    ),
    if (description.text.isNotEmpty) ...[space(16), Text(description.text)],
    space(24),
    if (mine)
      policy()
    else if (widget.report == null) ...[
      caption(audiences[audience]!),
      space(12),
      TextButton.icon(
        onPressed: busy ? null : report,
        icon: const Icon(Icons.flag_outlined),
        label: const Text('Report clip'),
      ),
    ],
    if (widget.report != null && !mine) ...[
      primary(
        'Dismiss report',
        busy ? null : () => moderate(false),
        secondary: true,
      ),
      space(12),
      primary('Remove clip', busy ? null : () => moderate(true)),
    ],
  ];
  @override
  Widget build(BuildContext context) {
    if (current == null) {
      return FeaturePage('Clip', [
        if (error == null)
          const LinearProgressIndicator()
        else ...[
          caption(error!),
          space(16),
          primary('Try again', load),
          space(12),
          primary(
            'Creator studio',
            () => context.go('/studio'),
            secondary: true,
          ),
        ],
      ], fallback: '/studio');
    }
    return FeaturePage(
      draft
          ? ['Edit clip', 'Style your clip', 'Review clip'][step]
          : widget.report != null
          ? 'Review report'
          : mine
          ? 'Your clip'
          : 'Shared clip',
      [
        if (busy) ...[const LinearProgressIndicator(), space(12)],
        if (error != null) ...[
          caption(error!),
          TextButton(onPressed: load, child: const Text('Reload clip')),
        ],
        if (!busy)
          ClipPlayer(
            key: ValueKey('${clip['revision']}-$step'),
            api: widget.api,
            clip: clip,
            video: clip['kind'] == 'video',
            report: widget.report,
            art: art,
            start: start,
            end: end,
            sticker: sticker.text,
          ),
        space(16),
        if (!busy)
          ...(draft
              ? switch (step) {
                  0 => trim(),
                  1 => style(),
                  _ => review(),
                }
              : published()),
      ],
      controller: scroll,
      tint: tonal,
      fallback: '/studio',
      onBack: () => step > 0 ? move(step - 1) : leave(),
      trailing: mine
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (draft)
                  IconButton(
                    tooltip: 'Save draft edits',
                    icon: const Icon(Icons.save_outlined),
                    onPressed: busy ? null : () => send('save', edits()),
                  ),
                IconButton(
                  tooltip: 'Delete clip',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: busy ? null : delete,
                ),
              ],
            )
          : null,
      bottom: draft
          ? primary(
              busy
                  ? 'Saving…'
                  : ['Style clip', 'Review clip', 'Publish clip'][step],
              busy
                  ? null
                  : step == 2
                  ? publish
                  : () => move(step + 1),
            )
          : primary(
              'Creator studio',
              () => context.go('/studio'),
              secondary: true,
            ),
    );
  }
}
