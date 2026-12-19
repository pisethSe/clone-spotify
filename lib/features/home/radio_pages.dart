import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../../core/widgets/record_art.dart';
import '../catalog/catalog.dart';
import '../catalog/music_catalog.dart';
import '../library/playlists.dart';
import '../player/preview_player.dart';
import '../player/preview_queue_order.dart';
import 'discovery.dart';
import 'discovery_widgets.dart';
import 'radio.dart';

const discoveryPath = '/home/for-you';
String stationPath(StationKind kind, [String id = '']) => Uri(
  path: '$discoveryPath/${kind.name}',
  queryParameters: id.isEmpty ? null : {'seed': id},
).toString();
const _violet = Color(0xff3b2754);
Widget _thumb(Release r, {bool portrait = false, double size = 48}) =>
    SizedBox.square(
      dimension: size,
      child: RecordArt(
        color: r.color,
        track: r.id,
        artist: portrait ? r.artist : null,
        radius: portrait ? size : 7,
      ),
    );
Widget _tune(BuildContext context) => action(
  'Tune recommendations',
  Icons.tune_rounded,
  () => context.push('$discoveryPath/tune'),
);
Widget _covers(List<Release> songs, double size) => ClipRRect(
  borderRadius: BorderRadius.circular(size * .08),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final offset in [0, 2])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final i in [offset, offset + 1])
              SizedBox.square(
                dimension: size / 2,
                child: RecordArt(
                  track: songs[i % songs.length].id,
                  color: songs[i % songs.length].color,
                  radius: 0,
                ),
              ),
          ],
        ),
    ],
  ),
);

class DiscoveryLink extends StatelessWidget {
  const DiscoveryLink({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Material(
      color: const Color(0xff292333),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(discoveryPath),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.graphic_eq_rounded, color: accent),
              const SizedBox(width: 11),
              Expanded(child: label('Discover Weekly & radio', size: 15)),
              const Icon(Icons.chevron_right, color: accent),
            ],
          ),
        ),
      ),
    ),
  );
}

class DiscoveryHub extends ConsumerStatefulWidget {
  const DiscoveryHub({super.key});
  @override
  ConsumerState<DiscoveryHub> createState() => _HubState();
}

class _HubState extends ConsumerState<DiscoveryHub> {
  int filter = 0;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(radioProvider);
    final mix = library.weekly;
    final artists = library.suggestedArtists;
    final small =
        MediaQuery.textScalerOf(context).scale(16) > 22 ||
        MediaQuery.sizeOf(context).width < 350;
    return FeaturePage(
      'Made for you',
      [
        pills(['For you', 'Artists', 'Moods', 'Genres'], filter, (n) {
          scroll.jumpTo(0);
          setState(() => filter = n);
        }),
        space(16),
        if (library.ranked.isEmpty)
          ..._empty(context, ref)
        else if (filter == 0) ...[
          Material(
            color: const Color(0xff604186),
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push(stationPath(StationKind.weekly)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _covers(mix.tracks, small ? 74 : 108),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          label('Discover Weekly', size: small ? 20 : 25),
                          space(6),
                          label(
                            'New every Monday',
                            size: 13,
                            color: const Color(0xffeedfff),
                            weight: FontWeight.w500,
                          ),
                          space(8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          space(21),
          _heading(
            'Songs for you',
            () => context.push(stationPath(StationKind.picks)),
          ),
          for (final r in library.ranked.take(3))
            _Suggestion(
              track: r,
              detail: library.reasons[r.id]!,
              onTap: () => context.push(stationPath(StationKind.song, r.id)),
            ),
          space(14),
          _heading('Artist radio', () {
            scroll.jumpTo(0);
            setState(() => filter = 1);
          }),
          space(8),
          _portraits(artists.isEmpty ? library.ranked : artists),
        ] else if (filter == 1) ...[
          label(
            artists.isEmpty ? 'Artists you follow' : 'Artists to explore',
            size: 23,
          ),
          space(5),
          caption('Open a station to hear an artist alongside related songs.'),
          space(12),
          for (final r in [
            ...artists,
            ...library.ranked.where((r) => library.artists.contains(r.artist)),
          ])
            _Suggestion(
              track: r,
              portrait: true,
              detail: library.reasons[r.id]!,
              onTap: () => context.push(stationPath(StationKind.artist, r.id)),
            ),
        ] else if (filter == 2) ...[
          label('Find your mood', size: 24),
          space(12),
          for (final mood in library.moods)
            _banner(library.build(StationKind.mood, mood.name), mood.name),
        ] else ...[
          label('Genre radio', size: 24),
          space(6),
          caption(
            'Each station starts with your chosen genre and branches into related styles.',
          ),
          space(16),
          for (final genre in library.genres)
            _banner(library.build(StationKind.genre, genre), genre),
        ],
      ],
      tint: _violet,
      trailing: _tune(context),
      controller: scroll,
    );
  }

  Widget _heading(String name, VoidCallback open) => Row(
    children: [
      Expanded(child: label(name, size: 22)),
      action('Explore $name', Icons.arrow_forward_rounded, open),
    ],
  );
  Widget _portraits(List<Release> tracks) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final r in tracks)
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: InkWell(
              onTap: () => context.push(stationPath(StationKind.artist, r.id)),
              child: SizedBox(
                width: 100,
                child: Column(
                  children: [
                    _thumb(r, portrait: true, size: 92),
                    space(6),
                    label(r.artist, center: true, size: 14),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
  Widget _banner(Station station, String id) {
    final lead = station.tracks.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Material(
        color: Color.lerp(panel, lead.color, .21),
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: () => context.push(stationPath(station.kind, id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _thumb(lead, size: 66),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label(station.title, size: 19),
                      space(4),
                      label(
                        'With ${lead.artist}',
                        size: 14,
                        weight: FontWeight.w400,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

List<Widget> _empty(BuildContext context, WidgetRef ref) => [
  space(18),
  const Icon(Icons.radio_rounded, size: 54, color: accent),
  space(20),
  label('No picks available', size: 24, center: true),
  space(12),
  if (ref.watch(hiddenRecommendationsProvider).isNotEmpty) ...[
    caption(
      'Restore hidden songs to include them in recommendations again.',
      center: true,
    ),
    space(16),
    primary(
      'Restore recommendations',
      () => ref.read(hiddenRecommendationsProvider.notifier).restoreAll(),
    ),
  ] else
    caption(
      'Try another station or check back when the catalog updates.',
      center: true,
    ),
];

class _Suggestion extends ConsumerWidget {
  const _Suggestion({
    required this.track,
    required this.detail,
    required this.onTap,
    this.portrait = false,
    this.active = false,
  });
  final Release track;
  final bool portrait, active;
  final String detail;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vote = ref.watch(tasteProvider.select((t) => t.feedback[track.id]));
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  _thumb(track, portrait: portrait, size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label(
                          portrait ? track.artist : track.title,
                          color: active ? accent : null,
                        ),
                        space(3),
                        label(
                          detail,
                          size: 14,
                          color: muted,
                          weight: FontWeight.w400,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        action('Recommendations for ${track.title}', switch (vote) {
          Vote.more => Icons.thumb_up_rounded,
          Vote.less => Icons.thumb_down_rounded,
          null => Icons.more_horiz,
        }, () => feedback(context, ref, track, detail)),
      ],
    );
  }
}

Future<void> feedback(
  BuildContext context,
  WidgetRef ref,
  Release track,
  String reason,
) async {
  final vote = ref.read(tasteProvider).feedback[track.id];
  final saved = ref.read(savedReleasesProvider).contains(track.id);
  final result = await choose(
    context,
    '${track.title}\n$reason',
    [
      vote == Vote.more ? 'Undo more like this' : 'More like this',
      vote == Vote.less ? 'Undo less like this' : 'Less like this',
      'Hide recommendation',
      saved ? 'Remove from library' : 'Save to library',
      'Song radio',
      'Artist radio',
      'View release',
      'View artist',
    ],
    icons: [
      Icons.thumb_up_outlined,
      Icons.thumb_down_outlined,
      Icons.remove_circle_outline,
      saved ? Icons.check_circle : Icons.add_circle_outline,
      Icons.radio_rounded,
      Icons.graphic_eq,
      Icons.album_outlined,
      Icons.person_outline,
    ],
  );
  if (result == null || !context.mounted) return;
  switch (result) {
    case 0:
    case 1:
      final next = result == 0 ? Vote.more : Vote.less;
      final controller = ref.read(tasteProvider.notifier);
      controller.respond(track.id, vote == next ? null : next);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              vote == next ? 'Feedback removed' : 'Recommendations updated',
            ),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                if (controller.isActive) controller.respond(track.id, vote);
              },
            ),
          ),
        );
    case 2:
      hideRecommendation(context, ref, track);
    case 3:
      ref.read(savedReleasesProvider.notifier).toggle(track.id);
    case 4:
    case 5:
      context.push(
        stationPath(
          result == 4 ? StationKind.song : StationKind.artist,
          track.id,
        ),
      );
    case 6:
      context.push('/home/release/${track.id}');
    case 7:
      final artist = ref
          .read(musicProvider)
          .artists
          .where((a) => a.name == track.artist)
          .firstOrNull;
      if (artist != null) context.push('/home/artist/${artist.id}');
  }
}

class StationPage extends ConsumerStatefulWidget {
  const StationPage(this.kind, this.seed, {super.key});
  final StationKind kind;
  final String seed;
  @override
  ConsumerState<StationPage> createState() => _StationPageState();
}

class _StationPageState extends ConsumerState<StationPage> {
  int variant = 0;
  Station? last;
  Taste? settings;
  String? catalogKey;
  @override
  Widget build(BuildContext context) {
    final library = ref.watch(radioProvider);
    final weekly = widget.kind == StationKind.weekly;
    // A play updates the listening log. Keep the visible station in queue order
    // until feedback, an availability change, a new week or an explicit refresh.
    final available = library.byId.keys.join('|');
    if (last == null ||
        settings != library.taste ||
        catalogKey != available ||
        last!.week != library.week) {
      last = library.build(widget.kind, widget.seed, variant);
      catalogKey = available;
      settings = library.taste;
    }
    final station = last!;
    if (station.tracks.isEmpty) {
      return FeaturePage(
        'Made for you',
        _empty(context, ref),
        fallback: discoveryPath,
      );
    }
    if (weekly) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            last == station &&
            ref.read(tasteProvider) == library.taste) {
          ref.read(tasteProvider.notifier).pin(station);
        }
      });
    }
    final lead = station.tracks.first;
    final source = station.source;
    final selected = ref.watch(
      previewQueueOrderProvider.select((q) => q.source == source),
    );
    final current = ref.watch(previewPlayerProvider);
    final active = selected && current?.status == PreviewStatus.playing;
    void play(Release song) {
      ref
          .read(previewPlayerProvider.notifier)
          .playFrom(song, station.tracks, source: source, title: station.title);
    }

    final canRefresh =
        station.tracks.length > (widget.kind == StationKind.mood ? 1 : 2) &&
        !weekly &&
        widget.kind != StationKind.picks;
    return FeaturePage(
      weekly
          ? 'Made for you'
          : widget.kind == StationKind.picks
          ? 'Recommendations'
          : 'Radio',
      [
        space(4),
        Center(
          child: weekly
              ? _covers(station.tracks, 166)
              : _thumb(
                  lead,
                  portrait: widget.kind == StationKind.artist,
                  size: 166,
                ),
        ),
        space(16),
        label(station.title, size: 27, center: true),
        space(6),
        caption(
          weekly
              ? '${station.tracks.length} picks · Updated every Monday'
              : '${station.tracks.length} songs · Based on your preferences',
          center: true,
        ),
        space(12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            action('Save as playlist', Icons.playlist_add_rounded, () {
              final lists = ref.read(playlistsProvider.notifier);
              final id = lists.create(station.title);
              if (id == null) {
                notice(
                  context,
                  'Your library is full. Remove a playlist first.',
                );
                return;
              }
              lists.addReleases(id, station.tracks.map((t) => t.id));
              context.push('/library/playlist/$id');
            }),
            IconButton.filled(
              tooltip: active ? 'Pause station' : 'Play station',
              icon: Icon(
                active ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 38,
              ),
              onPressed: () {
                final item = station.tracks
                    .where((t) => t.id == current?.release.id)
                    .firstOrNull;
                play(selected && item != null ? item : lead);
              },
            ),
            if (canRefresh)
              action(
                'New selection',
                Icons.refresh_rounded,
                () => setState(() {
                  variant++;
                  last = null;
                }),
              )
            else
              action(
                'Open queue',
                Icons.queue_music_rounded,
                () => context.push('/now-playing/queue'),
              ),
          ],
        ),
        space(16),
        for (final r in station.tracks)
          _Suggestion(
            track: r,
            detail: '${r.artist} · ${station.reasons[r.id]}',
            active: selected && r.id == current?.release.id,
            onTap: () => play(r),
          ),
        space(12),
        primary(
          'Explore more music',
          () => context.go(discoveryPath),
          secondary: true,
        ),
      ],
      tint: Color.lerp(panel, lead.color, .26),
      trailing: _tune(context),
      fallback: discoveryPath,
    );
  }
}

class TastePage extends ConsumerWidget {
  const TastePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(tasteProvider);
    final control = ref.read(tasteProvider.notifier);
    final tracks = ref.watch(musicProvider).tracks;
    final hidden = ref.watch(hiddenRecommendationsProvider);
    return FeaturePage(
      'Tune recommendations',
      [
        label('Your mix', size: 25),
        space(8),
        caption(
          'Choose how much familiar music appears in Discover Weekly and radio. Changes refresh your picks without changing the playing queue.',
        ),
        space(10),
        for (final b in Balance.values)
          featureRow(
            b.label,
            detail: switch (b) {
              Balance.balanced => 'A little of both',
              Balance.fresh => 'Prioritize songs you haven’t played or saved',
              Balance.familiar => 'Favor artists and songs you know',
            },
            end: Icon(
              prefs.balance == b
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: prefs.balance == b ? accent : muted,
            ),
            tap: () => control.adjust(balance: b),
          ),
        const Divider(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: label('Use listening history'),
          subtitle: caption(
            'Use the last four weeks of plays here. Your history and listening stats stay intact.',
          ),
          value: prefs.history,
          onChanged: (v) => control.adjust(history: v),
        ),
        space(18),
        label('Your feedback', size: 20),
        space(6),
        if (prefs.feedback.isEmpty)
          caption('Choose More like this or Less like this from a song’s menu.')
        else
          for (final e in prefs.feedback.entries)
            featureRow(
              tracks.where((r) => r.id == e.key).firstOrNull?.title ??
                  'Unavailable song',
              detail: e.value == Vote.more
                  ? 'More like this'
                  : 'Less like this',
              end: action(
                'Remove feedback for ${e.key}',
                Icons.close,
                () => control.respond(e.key, null),
              ),
            ),
        if (hidden.isNotEmpty)
          featureRow(
            'Hidden songs · ${hidden.length}',
            end: const ManageHidden(),
          ),
        space(16),
        primary('Reset preferences', () async {
          if (await choose(
                    context,
                    'Reset taste and feedback? Hidden songs stay hidden.',
                    ['Reset', 'Cancel'],
                  ) ==
                  0 &&
              context.mounted) {
            control.reset();
          }
        }, secondary: true),
      ],
      tint: _violet,
      fallback: discoveryPath,
    );
  }
}
