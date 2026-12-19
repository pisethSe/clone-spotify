import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../onboarding/listening_preferences.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';
import '../podcasts/saved_episodes.dart';
import '../player/mini_preview_bar.dart';
import 'shelf.dart';
import 'copies.dart';
import 'player.dart';

const spokenPath = '/home/spoken';
const _sea = Color(0xff224148);
Widget _art(Part t, [double size = 48]) => SizedBox.square(
  dimension: size,
  child: t.show != null ? PodcastCover(show: t.show!) : BookCover(t.book!),
);
Widget _link(BuildContext context, String title, String path, IconData icon) =>
    action(title, icon, () => context.push(path));

class BookCover extends StatelessWidget {
  const BookCover(this.book, {super.key});
  final Book book;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox.square(
          dimension: 240,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _Landscape(book.id == 'last-ferry')),
              Positioned(
                left: 19,
                top: 18,
                right: 10,
                child: Text(
                  book.id == 'last-ferry'
                      ? 'The Last\nFerry'
                      : 'A Field Guide\nto Quiet',
                  style: TextStyle(
                    color: book.id == 'last-ferry'
                        ? const Color(0xffffeacd)
                        : const Color(0xff33271b),
                    height: .98,
                    fontWeight: FontWeight.w900,
                    fontSize: book.id == 'last-ferry' ? 43 : 31,
                    letterSpacing: -1.4,
                  ),
                ),
              ),
              Positioned(
                left: 20,
                bottom: 14,
                child: Text(
                  book.author.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 2.6,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Landscape extends CustomPainter {
  _Landscape(this.sea);
  final bool sea;
  @override
  void paint(Canvas c, Size size) {
    final rect = Offset.zero & size;
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sea
              ? const [Color(0xff12303c), Color(0xff428089), Color(0xfff2bc93)]
              : const [Color(0xfff5dcaa), Color(0xffdf915f), Color(0xff63334a)],
        ).createShader(rect),
    );
    c.drawCircle(
      Offset(184, sea ? 94 : 102),
      sea ? 29 : 40,
      Paint()..color = const Color(0xffffeaba),
    );
    for (int j = 0; j < 3; j++) {
      final p = Path()..moveTo(0, 240);
      for (int i = 0; i <= 240; i += 4) {
        p.lineTo(
          i.toDouble(),
          126 +
              j * 18 +
              (sea ? 8 : 17) * math.sin(i / 34 + j * 3) +
              2 * math.cos(i / 8),
        );
      }
      p.lineTo(240, 240);
      p.close();
      c.drawPath(
        p,
        Paint()
          ..color = (sea
              ? const [Color(0xff31636b), Color(0xff173b4b), Color(0xff0f2334)]
              : const [
                  Color(0xffab5643),
                  Color(0xff71333e),
                  Color(0xff341e30),
                ])[j],
      );
    }
    if (sea) {
      for (int i = 0; i < 9; i++) {
        final dx = 174 + math.cos(i) * 6;
        c.drawLine(
          Offset(dx, 166 + i * 4),
          Offset(dx + 24 - i * 1.4, 166 + i * 4),
          Paint()..color = const Color(0xffffd4aa),
        );
      }
      c.drawPath(
        Path()
          ..moveTo(42, 177)
          ..lineTo(91, 177)
          ..lineTo(82, 184)
          ..lineTo(51, 184)
          ..close(),
        Paint()..color = const Color(0xfffac390),
      );
      c.drawPath(
        Path()
          ..moveTo(67, 143)
          ..lineTo(67, 174)
          ..lineTo(43, 174)
          ..close(),
        Paint()..color = Colors.white,
      );
    } else {
      for (final x in [5, 26, 190, 213, 239]) {
        c.drawPath(
          Path()
            ..moveTo(x - 20, 185)
            ..lineTo(x.toDouble(), 96.0 + x % 41)
            ..lineTo(x + 20, 185)
            ..close(),
          Paint()..color = const Color(0xff341e30),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Landscape old) => sea != old.sea;
}

class SpokenLink extends StatelessWidget {
  const SpokenLink({super.key});
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: badge(Icons.headphones_rounded),
    title: label('Podcasts & audiobooks'),
    subtitle: caption('Shows, chapters and bookmarks'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(spokenPath),
  );
}

class SpokenHub extends ConsumerStatefulWidget {
  const SpokenHub({super.key});
  @override
  ConsumerState<SpokenHub> createState() => _HubState();
}

class _HubState extends ConsumerState<SpokenHub> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final shelf = ref.watch(shelfProvider);
    final following = ref.watch(listeningPreferencesProvider).podcasts;
    final episodes = [
      for (final s in podcastCatalog)
        if (following.contains(s.name))
          for (final e in s.episodes) (date: e.date, t: spokenParts[e.id]!),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final saved = ref.watch(savedEpisodesProvider);
    final available = ref.watch(copiesProvider);
    final ordered = [...books]
      ..sort(
        (a, b) =>
            (shelf.saved.contains(b.id) ? 1 : 0) -
            (shelf.saved.contains(a.id) ? 1 : 0),
      );
    return FeaturePage(
      'Listen',
      [
        pills(
          ['Explore', 'Following', 'Saved', 'Downloads'],
          tab,
          (i) => setState(() => tab = i),
        ),
        space(18),
        if (tab == 0) ...[
          if (shelf.ongoing.isNotEmpty) ...[
            label('Continue listening', size: 22),
            for (final t in shelf.ongoing.take(3)) _partRow(context, t, shelf),
            space(14),
          ],
          label('Audiobooks', size: 24),
          space(12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, b) in ordered.indexed) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(
                  child: InkWell(
                    onTap: () => context.push('$spokenPath/book/${b.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(aspectRatio: 1, child: BookCover(b)),
                        space(9),
                        label(b.title),
                        space(2),
                        caption(b.author),
                        if (shelf.percent(b) > 0) ...[
                          space(6),
                          LinearProgressIndicator(
                            value: shelf.percent(b) / 100,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          space(24),
          label('Discover podcasts', size: 22),
          space(6),
          for (final s in podcastCatalog)
            featureRow(
              s.name,
              art: PodcastCover(show: s),
              detail: '${s.category} · ${s.episodes.length} episodes',
              tap: () => context.push('/home/podcast/${s.id}'),
              end: action(
                '${following.contains(s.name) ? "Unfollow" : "Follow"} ${s.name}',
                following.contains(s.name)
                    ? Icons.check_circle_rounded
                    : Icons.add_circle_outline,
                () => ref
                    .read(listeningPreferencesProvider.notifier)
                    .togglePodcast(s.name),
              ),
            ),
        ],
        if (tab == 1) ...[
          label('Latest episodes', size: 24),
          space(8),
          if (episodes.isEmpty) ...[
            caption('Follow a show to see its episodes here.'),
            space(18),
            primary('Find shows', () => setState(() => tab = 0)),
          ],
          for (final item in episodes) _partRow(context, item.t, shelf),
        ],
        if (tab == 2) ...[
          label('Your saved titles', size: 24),
          space(10),
          for (final b in books)
            if (shelf.saved.contains(b.id))
              featureRow(
                b.title,
                detail: '${shelf.percent(b)}% finished',
                art: BookCover(b),
                tap: () => context.push('$spokenPath/book/${b.id}'),
              ),
          for (final e in savedEpisodeEntries(saved))
            _partRow(context, spokenParts[e.episode.id]!, shelf),
          if (shelf.saved.isEmpty && saved.isEmpty)
            caption('Save a book or episode to find it here.'),
          space(16),
          label('Bookmarks', size: 22),
          space(8),
          ..._marks(context, ref, shelf.marks),
        ],
        if (tab == 3) ...[
          label('On this device', size: 24),
          space(6),
          caption(
            'Downloaded samples are available offline in this app. Removing a copy keeps your place.',
          ),
          space(12),
          if (available.isEmpty)
            caption(
              'Tap the download icon on an episode or chapter to keep a copy.',
            ),
          for (final id in available)
            _partRow(
              context,
              spokenParts[id]!,
              shelf,
              end: CopyButton(spokenParts[id]!),
            ),
        ],
      ],
      tint: _sea,
      trailing: _link(
        context,
        'All bookmarks',
        '$spokenPath/bookmarks',
        Icons.bookmarks_outlined,
      ),
    );
  }
}

Widget _partRow(BuildContext context, Part t, Shelf shelf, {Widget? end}) =>
    featureRow(
      t.title,
      art: _art(t),
      detail:
          '${t.detail} · ${shelf.done(t)
              ? "Finished"
              : shelf.resume(t) > 0
              ? "${timeLabel(t.ms - shelf.resume(t))} left"
              : timeLabel(t.ms)}',
      tap: () => context.push(t.route),
      end: end,
    );
List<Widget> _marks(BuildContext context, WidgetRef ref, List<Mark> marks) => [
  if (marks.isEmpty)
    caption('Bookmark a moment in the player to return to it here.'),
  for (final m in marks)
    featureRow(
      spokenParts[m.id]!.title,
      detail: '${timeLabel(m.ms)} · ${spokenParts[m.id]!.series}',
      art: _art(spokenParts[m.id]!),
      tap: () {
        final t = spokenParts[m.id]!;
        ref.read(voiceProvider.notifier).open(t, at: m.ms);
        context.push(t.route);
      },
      end: action(
        'Remove bookmark at ${timeLabel(m.ms)}',
        Icons.close,
        () => ref.read(shelfProvider.notifier).remove(m),
      ),
    ),
];

class BookmarksPage extends ConsumerWidget {
  const BookmarksPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => FeaturePage(
    'Bookmarks',
    _marks(context, ref, ref.watch(shelfProvider).marks),
    tint: _sea,
    fallback: spokenPath,
  );
}

class CopyButton extends ConsumerWidget {
  const CopyButton(this.part, {super.key});
  final Part part;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final has = ref.watch(copiesProvider).contains(part.id);
    final busy = ref.watch(copyingProvider);
    final text = part.book == null ? 'episode' : 'chapter';
    return IconButton(
      tooltip: has
          ? 'Remove download for ${part.title}'
          : 'Download $text · ${part.title}',
      icon: busy == part.id
          ? const SizedBox.square(
              dimension: 19,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              has
                  ? Icons.download_done_rounded
                  : Icons.download_for_offline_outlined,
              color: has ? accent : null,
            ),
      onPressed: busy != null
          ? null
          : () async {
              if (has &&
                  await choose(context, 'Remove this download?', [
                        'Remove from device',
                        'Cancel',
                      ]) !=
                      0) {
                return;
              }
              if (!context.mounted) return;
              try {
                await ref.read(copiesProvider.notifier).toggle(part);
                if (context.mounted) {
                  notice(
                    context,
                    has ? 'Download removed' : 'Ready for offline listening',
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  notice(
                    context,
                    'Could not update downloads. Check your connection and storage.',
                  );
                }
              }
            },
    );
  }
}

class BookPage extends ConsumerWidget {
  const BookPage(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = books.where((b) => b.id == id).firstOrNull;
    if (b == null) {
      return FeaturePage('Audiobooks', [
        caption('Book unavailable'),
      ], fallback: spokenPath);
    }
    final shelf = ref.watch(shelfProvider);
    final saved = shelf.saved.contains(id);
    final t = b.resume(shelf);
    final pc = shelf.percent(b);
    return FeaturePage(
      'Audiobook',
      [
        Center(child: _art(t, 185)),
        space(14),
        label(b.title, size: 27, center: true),
        space(6),
        caption('${b.author} · ${b.genre}', center: true),
        space(5),
        caption(
          '3 chapters · ${timeLabel(b.ms)} · $pc% finished',
          center: true,
        ),
        space(17),
        primary(
          pc == 100
              ? 'Listen again'
              : pc > 0
              ? 'Continue chapter ${t.number}'
              : 'Start listening',
          () {
            ref.read(voiceProvider.notifier).open(t);
            context.push(t.route);
          },
        ),
        space(22),
        label('Chapters', size: 21),
        space(8),
        for (final p in b.parts)
          featureRow(
            '${p.number}. ${p.title}',
            detail: shelf.done(p)
                ? 'Finished'
                : shelf.resume(p) > 0
                ? '${timeLabel(p.ms - shelf.resume(p))} left'
                : timeLabel(p.ms),
            tap: () => context.push(p.route),
            end: CopyButton(p),
          ),
        space(20),
        caption('Original short story · Synthetic narration'),
      ],
      tint: Color.lerp(panel, b.tint, .26),
      fallback: spokenPath,
      trailing: action(
        saved ? 'Remove book' : 'Save book',
        saved ? Icons.check_circle : Icons.add_circle_outline,
        () => ref.read(shelfProvider.notifier).toggleBook(b),
      ),
    );
  }
}

class EpisodeAudio extends ConsumerWidget {
  const EpisodeAudio(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = spokenParts[id]!;
    final shelf = ref.watch(shelfProvider);
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            icon: const Icon(Icons.headphones),
            onPressed: () => context.push(t.route),
            label: Text(
              shelf.done(t)
                  ? 'Listen again'
                  : shelf.resume(t) > 0
                  ? 'Resume at ${timeLabel(shelf.resume(t))}'
                  : 'Listen · ${timeLabel(t.ms)}',
            ),
          ),
        ),
        CopyButton(t),
      ],
    );
  }
}

class SpokenBar extends ConsumerWidget {
  const SpokenBar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(voiceProvider);
    if (v == null) {
      return AnimatedSize(
        alignment: Alignment.bottomCenter,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: const MiniPreviewBar(),
      );
    }
    final ctrl = ref.read(voiceProvider.notifier);
    final t = v.part;
    final playing = v.status == VoiceStatus.playing;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Material(
        color: Color.lerp(panel, t.tint, .21),
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => context.push(t.route),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          _art(t, 38),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              v.status == VoiceStatus.failed
                                  ? 'Try again · ${t.title}'
                                  : t.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                action(
                  playing ? 'Pause narration' : 'Play narration',
                  playing ? Icons.pause : Icons.play_arrow,
                  () => ctrl.toggle(t),
                ),
                action('Close spoken player', Icons.close, ctrl.dismiss),
              ],
            ),
            LinearProgressIndicator(value: v.ms / t.ms, minHeight: 2),
          ],
        ),
      ),
    );
  }
}

class VoicePage extends ConsumerStatefulWidget {
  const VoicePage(this.id, {super.key});
  final String id;
  @override
  ConsumerState<VoicePage> createState() => _VoiceState();
}

class _VoiceState extends ConsumerState<VoicePage> {
  double? scrub;
  late String id = widget.id;
  @override
  Widget build(BuildContext context) {
    final t = spokenParts[id];
    if (t == null) {
      return FeaturePage('Listen', [
        caption('Sample unavailable'),
      ], fallback: spokenPath);
    }
    final shelf = ref.watch(shelfProvider);
    final v = ref.watch(voiceProvider);
    final player = ref.read(voiceProvider.notifier);
    final book = t.book;
    ref.listen(voiceProvider, (before, after) {
      if (book != null &&
          before?.part == t &&
          after != null &&
          after.part != t &&
          after.part.book == book &&
          ModalRoute.of(context)?.isCurrent == true) {
        context.pushReplacement(after.part.route);
      }
    });
    final on = v?.part == t;
    final playing = on && v?.status == VoiceStatus.playing;
    final loading = on && v?.status == VoiceStatus.loading;
    final ms = on ? v!.ms : shelf.resume(t);
    final show = t.show;
    final timer = ref.watch(bedtimeProvider);
    final marks = shelf.marks.where((m) => m.id == id).toList();
    final heading = book == null
        ? 'Episode'
        : 'Chapter ${t.number} of ${book.parts.length}';
    final kind = book == null ? 'episode' : 'chapter';
    void seek(int to) {
      final safe = to.clamp(0, t.ms - 1);
      if (on) {
        player.seek(Duration(milliseconds: safe));
      } else {
        ref.read(shelfProvider.notifier).record(t, safe);
      }
    }

    Future<void> rate() async {
      final i = await choose(context, 'Playback speed', [
        for (final speed in speeds) speedLabel(speed),
      ], selected: speeds.indexOf(shelf.speed));
      if (i != null && mounted) player.speed(speeds[i]);
    }

    Future<void> bedtime() async {
      final i = await choose(context, 'Sleep timer', [
        'End of $kind',
        '5 minutes',
        '15 minutes',
        '30 minutes',
        '60 minutes',
        if (timer != null) 'Cancel timer',
      ]);
      if (i != null && mounted) {
        ref
            .read(bedtimeProvider.notifier)
            .set(i == 5 ? null : Duration(minutes: [0, 5, 15, 30, 60][i]));
      }
    }

    return FeaturePage(
      heading,
      [
        Center(
          child: _art(t, math.min(240, MediaQuery.sizeOf(context).width * .57)),
        ),
        space(18),
        label(t.title, size: 26, center: true),
        space(4),
        TextButton(
          onPressed: () => context.push(
            book == null
                ? '/home/podcast/${show!.id}'
                : '$spokenPath/book/${book.id}',
          ),
          child: Text(t.series, textAlign: TextAlign.center),
        ),
        if (on && v?.status == VoiceStatus.failed)
          caption(
            'Audio unavailable. Check your connection and tap play to retry.',
            center: true,
          ),
        Slider(
          min: 0,
          max: t.ms.toDouble(),
          value: scrub ?? ms.toDouble(),
          semanticFormatterCallback: (n) => timeLabel(n.round()),
          onChanged: loading ? null : (n) => setState(() => scrub = n),
          onChangeEnd: (n) {
            seek(n.round());
            setState(() => scrub = null);
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            caption(timeLabel(scrub?.round() ?? ms)),
            caption(timeLabel(t.ms)),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            action(
              'Back 15 seconds',
              Icons.replay_rounded,
              () => seek(ms - 15000),
            ),
            IconButton.filled(
              tooltip: playing ? 'Pause $kind' : 'Play $kind',
              onPressed: loading ? null : () => player.toggle(t),
              icon: loading
                  ? const SizedBox.square(
                      dimension: 36,
                      child: CircularProgressIndicator(),
                    )
                  : Icon(
                      playing ? Icons.pause : Icons.play_arrow_rounded,
                      size: 44,
                    ),
            ),
            action(
              'Forward 15 seconds',
              Icons.forward_rounded,
              () => seek(ms + 15000),
            ),
          ],
        ),
        space(12),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(onPressed: rate, child: Text(speedLabel(shelf.speed))),
            action('Add bookmark', Icons.bookmark_add_outlined, () {
              final ok = ref.read(shelfProvider.notifier).mark(t, ms);
              notice(
                context,
                ok
                    ? 'Bookmark added at ${timeLabel(ms)}'
                    : shelf.marks.length >= 100
                    ? 'Remove a bookmark to add more.'
                    : 'Already bookmarked at this time',
              );
            }),
            action(
              'Sleep timer',
              timer == null ? Icons.bedtime_outlined : Icons.bedtime,
              bedtime,
            ),
            CopyButton(t),
          ],
        ),
        if (timer != null)
          caption(
            timer.millisecondsSinceEpoch == 0
                ? 'Stop at the end of this $kind'
                : 'Stop at ${TimeOfDay.fromDateTime(timer).format(context)}',
            center: true,
          ),
        if (book != null) ...[
          space(10),
          featureRow(
            'Chapters',
            detail: '${book.title} · ${book.author}',
            art: BookCover(book),
            tap: () async {
              final n = await choose(context, 'Choose a chapter', [
                for (final p in book.parts) '${p.number}. ${p.title}',
              ], selected: t.number! - 1);
              if (n != null && context.mounted && book.parts[n] != t) {
                if (on) {
                  player.open(book.parts[n]);
                } else {
                  context.pushReplacement(book.parts[n].route);
                }
              }
            },
          ),
        ],
        if (marks.isNotEmpty) ...[
          space(14),
          label('Bookmarks', size: 20),
          for (final m in marks)
            featureRow(
              timeLabel(m.ms),
              tap: () => seek(m.ms),
              art: badge(Icons.bookmark_outline),
              end: action(
                'Remove bookmark at ${timeLabel(m.ms)}',
                Icons.close,
                () => ref.read(shelfProvider.notifier).remove(m),
              ),
            ),
        ],
        space(20),
        label('Transcript', size: 20),
        space(6),
        caption('Sample · Synthetic narration'),
        space(9),
        Text(t.script, style: const TextStyle(fontSize: 17, height: 1.6)),
        space(24),
      ],
      tint: Color.lerp(panel, t.tint, .29),
      fallback: spokenPath,
      trailing: _link(
        context,
        'All bookmarks',
        '$spokenPath/bookmarks',
        Icons.bookmarks_outlined,
      ),
    );
  }
}
