import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../catalog/catalog.dart';
import '../account/account.dart';
import 'recorder_page.dart';
import 'clip_api.dart';
import 'creator_studio.dart';

String clockText(num seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, "0")}:${(seconds.toInt() % 60).toString().padLeft(2, "0")}';

class _Clip {
  bool video = false, comments = true;
  String name = 'Studio demo', caption = '', sticker = 'On repeat';
  int art = 3, length = 18, audience = 0;
  RangeValues range = const RangeValues(3, 15);
  void reset(bool isVideo, int seconds) {
    video = isVideo;
    length = seconds;
    range = seconds >= 18
        ? RangeValues(3, seconds - 3.0)
        : RangeValues(0, seconds.toDouble());
    caption = '';
    name = 'Studio demo';
    sticker = 'On repeat';
    art = 3;
    audience = 0;
    comments = true;
  }
}

final _clip = Provider((_) => _Clip());
const _marks = ['★', '✦', '♫', '♡', '◉', '♪', '◎', '◌'];
const _privacy = ['Followers only', 'Only me', 'Everyone'];

class CapturePage extends ConsumerStatefulWidget {
  const CapturePage(this.view, {super.key});
  final String view;
  @override
  ConsumerState<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends ConsumerState<CapturePage> {
  late final clip = ref.read(_clip);
  late final TextEditingController input;

  @override
  void initState() {
    super.initState();
    input = TextEditingController(text: clip.caption);
  }

  late int mode = widget.view == 'video-recorder' ? 1 : 0;
  late int seconds = mode == 0 ? 18 : 0;
  int style = 1, limit = 60;
  bool flipped = false, complete = false;
  Timer? timer;
  bool get recording => timer?.isActive ?? false;
  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    super.dispose();
  }

  void toggle() {
    if (recording) {
      timer?.cancel();
      setState(() {});
      return;
    }
    if (seconds >= limit) seconds = 0;
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => seconds++);
      if (seconds >= limit) {
        t.cancel();
      }
    });
    setState(() {});
  }

  Future<void> edit(
    String title,
    String initial,
    ValueChanged<String> save,
  ) async {
    String text = initial;
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLength: 28,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, text.trim()),
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (mounted && answer != null && answer.isNotEmpty) {
      setState(() => save(answer));
    }
  }

  Widget wave(Color color, {bool editing = false}) => SizedBox(
    height: 156,
    child: LayoutBuilder(
      builder: (_, box) {
        final width = box.maxWidth;
        final a = editing ? clip.range.start / clip.length : 0.0;
        final b = editing ? clip.range.end / clip.length : .57;
        return Stack(
          alignment: Alignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (int i = 0; i < 69; i++)
                  Container(
                    width: width / 118,
                    height:
                        18 +
                        (math.sin(.33 * i + seconds * .2) *
                                math.sin(.69 * i) *
                                105)
                            .abs(),
                    decoration: BoxDecoration(
                      color: i / 69 >= a && i / 69 <= b ? color : tonal,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
            if (editing)
              Positioned(
                left: a * width,
                right: (1 - b) * width,
                top: 2,
                bottom: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color, width: 2),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
  Future<void> scan() async {
    final i = await choose(
      context,
      'Choose a sample code',
      ['Violet Skies', 'Listening session'],
      icons: [Icons.album_outlined, Icons.groups_outlined],
    );
    if (!mounted) return;
    if (i == 0) context.go('/home/release/violet-skies');
    if (i == 1) context.push('/session?join=1');
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    if (account != null && account.signedIn && widget.view != 'scan') {
      if (widget.view == 'record' || widget.view == 'video-recorder') {
        return RecorderPage(
          ClipApi(account),
          video: widget.view == 'video-recorder',
        );
      }
      return const CreatorStudio();
    }
    switch (widget.view) {
      case 'scan':
        return FeaturePage(
          'Scan a code',
          [
            space(44),
            Container(
              height: 345,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(colors: [tonal, panel]),
              ),
              child: Container(
                margin: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent, width: 2),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    sleeve(0, 194),
                    const Divider(thickness: 2, color: accent),
                  ],
                ),
              ),
            ),
            space(40),
            label(
              'Point your camera at a Sidewave code.',
              size: 17,
              center: true,
            ),
            space(12),
            caption('Try a sample code in this preview.', center: true),
          ],
          trailing: action('Choose photo', Icons.image_outlined, scan),
          bottom: primary('Choose a photo', scan, secondary: true),
        );
      case 'record':
      case 'video-recorder':
        return FeaturePage(
          'Record a clip',
          [
            pills(['Audio', 'Video'], mode, (i) {
              if (i == mode) return;
              timer?.cancel();
              setState(() {
                mode = i;
                seconds = 0;
              });
            }),
            space(22),
            SizedBox(
              height: (MediaQuery.sizeOf(context).height * .42).clamp(190, 365),
              child: mode == 0
                  ? Center(child: wave(accent))
                  : Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(21),
                        gradient: LinearGradient(
                          begin: flipped
                              ? Alignment.topRight
                              : Alignment.topLeft,
                          end: Alignment.bottomCenter,
                          colors: const [Color(0xff48345f), panel],
                        ),
                      ),
                      child: Icon(
                        flipped
                            ? Icons.cameraswitch_outlined
                            : Icons.camera_alt_outlined,
                        size: 72,
                        color: muted,
                      ),
                    ),
            ),
            space(26),
            label(clockText(seconds), size: 36, center: true),
            space(15),
            caption('Sample capture · $limit second limit', center: true),
          ],
          trailing: action('Clip length', Icons.settings_outlined, () async {
            final n = await choose(context, 'Clip length', [
              '30 seconds',
              '60 seconds',
              '90 seconds',
            ], selected: limit ~/ 30 - 1);
            if (n != null && mounted) {
              timer?.cancel();
              setState(() {
                limit = (n + 1) * 30;
                seconds = math.min(seconds, limit);
              });
            }
          }),
          bottom: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              action('Discard clip', Icons.delete_outline, () {
                timer?.cancel();
                setState(() => seconds = 0);
              }),
              Semantics(
                button: true,
                label: recording ? 'Stop recording' : 'Start recording',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: toggle,
                  child: Container(
                    width: 78,
                    height: 78,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: recording ? 30 : 60,
                      height: recording ? 30 : 60,
                      decoration: BoxDecoration(
                        color: const Color(0xfff5b4a3),
                        borderRadius: BorderRadius.circular(recording ? 6 : 30),
                      ),
                    ),
                  ),
                ),
              ),
              if (mode == 1 && seconds == 0)
                action(
                  'Flip camera',
                  Icons.cameraswitch_outlined,
                  () => setState(() => flipped = !flipped),
                )
              else
                action('Edit clip', Icons.check, () {
                  if (seconds == 0) {
                    notice(context, 'Record a sample first.');
                    return;
                  }
                  timer?.cancel();
                  setState(() => clip.reset(mode == 1, seconds));
                  context.push('/trim');
                }),
            ],
          ),
        );
      case 'trim':
        return FeaturePage(
          'Edit clip',
          [
            space(24),
            sleeve(clip.art, 166),
            space(22),
            label(clip.name, size: 24, center: true),
            space(48),
            wave(catalog[clip.art].color, editing: true),
            RangeSlider(
              min: 0,
              max: clip.length.toDouble(),
              values: clip.range,
              divisions: clip.length,
              activeColor: catalog[clip.art].color,
              onChanged: (values) {
                if (values.end > values.start) {
                  setState(() => clip.range = values);
                }
              },
            ),
            caption(
              '${clockText(clip.range.start)} – ${clockText(clip.range.end)}',
              center: true,
            ),
            space(28),
            featureRow(
              'Trim to selection',
              detail: '${(clip.range.end - clip.range.start).round()} seconds',
              art: badge(Icons.content_cut),
              end: const Icon(Icons.check, color: accent),
              tap: () => context.push('/style'),
            ),
          ],
          trailing: action(
            'Style clip',
            Icons.check,
            () => context.push('/style'),
          ),
        );
      case 'style':
        final words = ['On repeat', 'First take', 'New music', 'In the studio'];
        return FeaturePage(
          'Style your clip',
          [
            space(14),
            Center(
              child: SizedBox.square(
                dimension: 290,
                child: Stack(
                  children: [
                    sleeve(clip.art, 290),
                    Positioned(
                      left: 20,
                      bottom: 22,
                      right: 16,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          backgroundColor: catalog[7].color,
                          label: label(clip.sticker, color: ink, size: 14),
                          onPressed: () => edit(
                            'Edit sticker',
                            clip.sticker,
                            (v) => clip.sticker = v,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            space(38),
            pills(
              ['Effects', 'Stickers', 'Text'],
              style,
              (i) => setState(() => style = i),
            ),
            space(28),
            if (style == 2) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final text in words)
                    ActionChip(
                      label: Text(text),
                      onPressed: () => setState(() => clip.sticker = text),
                    ),
                ],
              ),
              space(20),
              primary(
                'Add text',
                () => edit('Add text', clip.sticker, (v) => clip.sticker = v),
                secondary: true,
              ),
            ] else
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 4,
                crossAxisSpacing: 11,
                mainAxisSpacing: 11,
                children: [
                  for (int i = 0; i < 8; i++)
                    Material(
                      color: panel,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => setState(() {
                          if (style == 0) {
                            clip.art = i;
                          } else {
                            clip.sticker = _marks[i];
                          }
                        }),
                        child: style == 0
                            ? sleeve(i, 90)
                            : Center(
                                child: Icon(
                                  const [
                                    Icons.star_outline,
                                    Icons.auto_awesome,
                                    Icons.graphic_eq,
                                    Icons.favorite_border,
                                    Icons.headphones,
                                    Icons.mic_none,
                                    Icons.album,
                                    Icons.radio,
                                  ][i],
                                  size: 33,
                                  color: catalog[i].color,
                                ),
                              ),
                      ),
                    ),
                ],
              ),
          ],
          trailing: action(
            'Review clip',
            Icons.check,
            () => context.push('/upload'),
          ),
        );
      default:
        if (complete) {
          return FeaturePage('Clip preview', [
            space(46),
            sleeve(clip.art, 218),
            space(22),
            label(clip.name, center: true, size: 26),
            space(14),
            caption(clip.sticker, center: true),
            space(12),
            caption(
              '${(clip.range.end - clip.range.start).round()} seconds · ${_privacy[clip.audience]} · Comments ${clip.comments ? "on" : "off"}',
              center: true,
            ),
            space(28),
            label(clip.caption, center: true),
            space(33),
            caption(
              'Saved in this preview. No files were uploaded.',
              center: true,
            ),
          ], bottom: primary('Done', () => context.go('/library')));
        }
        return FeaturePage('Upload', [
          space(25),
          featureRow(
            clip.name,
            detail:
                '${clip.video ? "Video" : "Audio"} · ${(clip.range.end - clip.range.start).round()} seconds',
            art: sleeve(clip.art),
            end: const Icon(Icons.edit_outlined),
            tap: () => edit('Clip name', clip.name, (s) => clip.name = s),
          ),
          space(48),
          label('Add a caption', size: 20),
          space(18),
          TextField(
            controller: input,
            maxLines: 4,
            maxLength: 240,
            decoration: const InputDecoration(hintText: 'Write a caption…'),
            onChanged: (s) => clip.caption = s,
          ),
          space(20),
          featureRow(
            'Who can listen?',
            detail: _privacy[clip.audience],
            art: badge(Icons.people_outline),
            tap: () async {
              final n = await choose(
                context,
                'Who can listen?',
                _privacy,
                selected: clip.audience,
              );
              if (n != null && mounted) setState(() => clip.audience = n);
            },
          ),
          featureRow(
            'Allow comments',
            art: badge(Icons.chat_bubble_outline),
            end: Icon(
              clip.comments ? Icons.check : Icons.remove,
              color: accent,
            ),
            tap: () => setState(() => clip.comments = !clip.comments),
          ),
          space(22),
          caption('Preview only. Nothing will be published.', center: true),
        ], bottom: primary('Upload clip', () => setState(() => complete = true)));
    }
  }
}
