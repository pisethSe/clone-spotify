import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../catalog/catalog.dart';
import '../catalog/artist_catalog.dart';
import '../catalog/artist_mark.dart';
import '../events/concerts.dart';
import 'capture.dart';
import '../account/account.dart';
import '../player/player_preferences.dart';
import '../player/audio_output.dart';
import '../together/download_page.dart';
import '../together/room_page.dart';

final _localCalendar = Provider((_) => <String>{});
const devices = [
  'This iPhone',
  'Living room',
  'MacBook Pro',
  'Headphones',
  'AirPlay',
];

class DiscoveryPage extends ConsumerStatefulWidget {
  const DiscoveryPage(this.view, this.params, {super.key});
  final String view;
  final Map<String, String> params;
  @override
  ConsumerState<DiscoveryPage> createState() => _DiscoveryPageState();
}

class _DiscoveryPageState extends ConsumerState<DiscoveryPage> {
  late final artist = artistCatalog.firstWhere(
    (a) => a.id == widget.params['creator'],
    orElse: () => artistCatalog.first,
  );
  late final track = catalog.firstWhere((s) => s.artist == artist.name);
  int slide = 1, device = 0, month = 1, day = 15, offset = 0;
  String city = 'All cities';
  late bool active = widget.params['join'] == '1';
  String prompt = 'Something quiet for reading';
  final history = [
    'Something quiet for reading',
    'Electronic music for a run',
    'Jazz for Sunday morning',
  ];
  double position = 94;
  Timer? playback;
  @override
  void dispose() {
    playback?.cancel();
    super.dispose();
  }

  void play() {
    if (playback?.isActive ?? false) {
      playback?.cancel();
      setState(() {});
      return;
    }
    if (position == 202) position = 0;
    playback = Timer.periodic(const Duration(seconds: 1), (t) {
      if (position >= 201) t.cancel();
      setState(() => position = (position + 1).clamp(0, 202));
    });
    setState(() {});
  }

  void ask(String text) => setState(() {
    prompt = text;
    offset = 0;
    history
      ..remove(text)
      ..insert(0, text);
  });
  @override
  Widget build(BuildContext context) {
    if (ref.watch(accountProvider)?.signedIn == true) {
      if (widget.view == 'devices') return const DownloadPage('devices');
      if (widget.view == 'session') {
        return RoomPage(
          join: widget.params['join'] == '1',
          invitation: int.tryParse(widget.params['message'] ?? ''),
        );
      }
    }
    switch (widget.view) {
      case 'story':
        final heading = [
          'On the road',
          'In the studio',
          'Live session',
          'Out now',
        ][slide];
        return FeaturePage(
          null,
          [
            Row(
              children: [
                for (int i = 0; i < 4; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => slide = i),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 10,
                        ),
                        child: Container(
                          height: 3,
                          color: i <= slide ? Colors.white : tonal,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Row(
              children: [
                ArtistMark(artist: artist, size: 42),
                const SizedBox(width: 12),
                Expanded(child: label(artist.name, size: 17)),
                action('Close story', Icons.close, () => back(context)),
              ],
            ),
            space(44),
            GestureDetector(
              onHorizontalDragEnd: (details) => setState(
                () => slide =
                    (slide + ((details.primaryVelocity ?? 0) < 0 ? 1 : -1))
                        .clamp(0, 3),
              ),
              onTap: () => setState(() => slide = (slide + 1) % 4),
              child: sleeve(slide == 2 ? 6 : catalog.indexOf(track), 304),
            ),
            space(42),
            label(heading, size: 36),
            space(20),
            caption(
              [
                'See where ${artist.name} plays next.',
                'The first time we played ${track.title} together, it was nearly morning.',
                'West of Arden performs After the Bridge at Echo Hall.',
                'Hear ${track.title} by ${artist.name}.',
              ][slide],
            ),
          ],
          tint: const Color(0xff5f4380),
          bottom: primary(
            slide == 0
                ? 'Tour dates'
                : slide == 2
                ? 'Watch live session'
                : 'Listen to ${track.title}',
            () {
              if (slide == 2) {
                context.push('/video');
              } else {
                context.go(
                  slide == 0
                      ? '/search/events/tour/${artist.id}'
                      : '/home/release/${track.id}',
                );
              }
            },
          ),
        );
      case 'video':
        final playing = playback?.isActive ?? false;
        return FeaturePage(
          'Live session',
          [
            space(56),
            Container(
              height: 245,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xff432e5b), Color(0xff995771)],
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  for (int i = 0; i < 6; i++)
                    Positioned(
                      left: 73.0 * i - 45,
                      top: -56,
                      child: Transform.rotate(
                        angle: -.41,
                        child: Container(
                          width: 46,
                          height: 368,
                          color: const Color(0x35ffc2e4),
                        ),
                      ),
                    ),
                  const Icon(Icons.mic_none, size: 94),
                  Positioned(
                    bottom: 21,
                    left: 17,
                    child: label('LIVE  /  STUDIO 3', size: 15),
                  ),
                ],
              ),
            ),
            space(41),
            label('After the Bridge', size: 26),
            space(12),
            caption('West of Arden · Live at Echo Hall'),
            space(34),
            Slider(
              value: position,
              max: 202,
              onChanged: (v) => setState(() => position = v),
            ),
            caption('${clockText(position)}  /  03:22'),
            space(30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                action(
                  'Back 10 seconds',
                  Icons.replay_10,
                  () =>
                      setState(() => position = (position - 10).clamp(0, 202)),
                ),
                IconButton.filled(
                  iconSize: 33,
                  padding: const EdgeInsets.all(16),
                  tooltip: playing ? 'Pause video' : 'Play video',
                  onPressed: play,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                ),
                action(
                  'Forward 10 seconds',
                  Icons.forward_10,
                  () =>
                      setState(() => position = (position + 10).clamp(0, 202)),
                ),
              ],
            ),
          ],
          tint: const Color(0xff3c3050),
          trailing: action('Session options', Icons.more_horiz, () async {
            final n = await choose(context, 'Live session', [
              'Start over',
              'View release',
            ]);
            if (!context.mounted) return;
            if (n == 0) setState(() => position = 0);
            if (n == 1) context.go('/home/release/after-the-bridge');
          }),
        );
      case 'ask':
        final saved = ref.watch(savedReleasesProvider);
        final terms = prompt
            .toLowerCase()
            .split(RegExp(r'\s+'))
            .where((w) => w.length > 2);
        final matches = <int>{
          for (final (i, r) in catalog.indexed)
            if (terms.any(
              ('${r.artist} ${r.title} ${r.genre}').toLowerCase().contains,
            ))
              i,
        };
        if (prompt.contains('run')) matches.addAll([2, 6]);
        matches.addAll([5, 0, 2, 3, 7, 1, 4, 6]);
        return FeaturePage(
          'Ask Sidewave',
          [
            space(23),
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.auto_awesome_outlined, size: 35, color: accent),
            ),
            space(23),
            label('What are you in the mood for?', size: 25),
            space(54),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 17,
                  horizontal: 19,
                ),
                decoration: BoxDecoration(
                  color: tonal,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: label(prompt, weight: FontWeight.w500),
              ),
            ),
            space(32),
            caption(
              prompt.contains('quiet') && offset == 0
                  ? 'Try these two slow, spacious tracks.'
                  : 'Try these two tracks from your catalog.',
            ),
            space(18),
            for (final i in matches.skip(offset).take(2))
              featureRow(
                catalog[i].title,
                detail: catalog[i].artist,
                art: sleeve(i),
                tap: () => context.go('/home/release/${catalog[i].id}'),
                end: action(
                  'Save ${catalog[i].title}',
                  saved.contains(catalog[i].id)
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                  () => ref
                      .read(savedReleasesProvider.notifier)
                      .toggle(catalog[i].id),
                ),
              ),
            space(18),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                label: const Text('More like these'),
                onPressed: () => setState(() => offset = (offset + 2) % 8),
              ),
            ),
          ],
          bottom: Composer('Ask about music', ask),
          trailing: action('Prompt history', Icons.history, () async {
            final n = await choose(context, 'Prompt history', history);
            if (n != null && mounted) ask(history[n]);
          }),
        );
      case 'calendar':
        final saved = ref.read(_localCalendar);
        final first = DateTime.utc(2027, month, 1).weekday - 1;
        final all = concerts.where(
          (e) =>
              e.month == month &&
              (city == 'All cities' || city == e.venue.city),
        );
        final shows = all.where((e) => e.day == day);
        final current = DateTime.utc(2027, month, day);
        return FeaturePage(
          'Calendar',
          [
            space(23),
            Row(
              children: [
                if (month == 2)
                  action(
                    'Previous month',
                    Icons.chevron_left,
                    () => setState(() {
                      month = 1;
                      day = 15;
                    }),
                  ),
                Expanded(
                  child: label(
                    month == 1 ? 'January 2027' : 'February 2027',
                    size: 23,
                  ),
                ),
                if (month == 1)
                  action(
                    'Next month',
                    Icons.chevron_right,
                    () => setState(() {
                      month = 2;
                      day = 6;
                    }),
                  ),
              ],
            ),
            space(22),
            Row(
              children: [
                for (final letter in 'MTWTFSS'.split(''))
                  Expanded(child: caption(letter, center: true)),
              ],
            ),
            space(12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 7,
              children: [
                for (int i = 0; i < first; i++) const SizedBox.shrink(),
                for (int d = 1; d <= (month == 1 ? 31 : 28); d++)
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      TextButton(
                        onPressed: () => setState(() => day = d),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                          backgroundColor: day == d ? accent : null,
                          foregroundColor: day == d ? ink : Colors.white,
                        ),
                        child: Text('$d'),
                      ),
                      if (day != d && all.any((e) => e.day == d))
                        const Positioned(
                          bottom: 2,
                          child: CircleAvatar(
                            radius: 3,
                            backgroundColor: accent,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            space(30),
            label(
              MaterialLocalizations.of(context).formatFullDate(current),
              size: 20,
            ),
            space(18),
            if (shows.isEmpty) caption('No shows on this day.'),
            for (final event in shows) ...[
              featureRow(
                event.artist.name,
                detail: '8 PM · ${event.venue.title}',
                art: ArtistMark(artist: event.artist, size: 48),
                tap: () => context.go(event.link),
              ),
              space(24),
              primary(
                saved.contains(event.id)
                    ? 'Added to calendar'
                    : 'Add to calendar',
                () => setState(() {
                  if (!saved.add(event.id)) saved.remove(event.id);
                }),
              ),
            ],
          ],
          trailing: action('Filter by city', Icons.filter_list, () async {
            final cities = [
              'All cities',
              ...Venue.values.map((v) => v.city).toSet(),
            ];
            final i = await choose(
              context,
              'Filter by city',
              cities,
              selected: cities.indexOf(city),
            );
            if (i != null && mounted) setState(() => city = cities[i]);
          }),
        );
      case 'devices':
        if (nativeIOS) {
          return FeaturePage('Listening devices', [
            const AudioOutput(),
            space(16),
            caption('Use the AirPlay button to choose where your audio plays.'),
            space(24),
            featureRow(
              'Start a session',
              art: badge(Icons.groups_outlined),
              tap: () => context.push('/session'),
            ),
          ]);
        }
        Widget deviceRow(int i) => featureRow(
          devices[i],
          detail: device == i
              ? 'Playing Violet Skies'
              : const [
                  'Local device',
                  'Wi-Fi',
                  'Wi-Fi',
                  'Bluetooth',
                  'Wireless',
                ][i],
          art: badge(
            const [
              Icons.phone_iphone,
              Icons.speaker_outlined,
              Icons.laptop,
              Icons.headphones,
              Icons.airplay,
            ][i],
          ),
          end: device == i ? const Icon(Icons.check, color: accent) : null,
          tap: () => setState(() => device = i),
        );
        return FeaturePage(
          'Choose a device',
          [
            space(35),
            deviceRow(device),
            space(40),
            label('Available devices', size: 21),
            space(14),
            for (int i = 0; i < 4; i++)
              if (i != device) deviceRow(i),
            space(14),
            featureRow(
              'Start a session',
              art: badge(Icons.groups_outlined),
              tap: () => context.push('/session'),
            ),
          ],
          bottom: primary(
            'AirPlay',
            () => setState(() => device = 4),
            secondary: true,
          ),
        );
      default:
        return FeaturePage(
          active ? 'Listening session' : 'Start a session',
          [
            space(48),
            sleeve(2, 197),
            space(31),
            label(
              active ? 'Session active' : 'Listen together',
              size: 28,
              center: true,
            ),
            space(23),
            caption(
              active ? 'Your preview code is SW 428.' : 'Invite friends to add songs and control the queue from their phones.',
              center: true,
            ),
            space(88),
            primary(
              active ? 'End session' : 'Start session',
              () => setState(() => active = !active),
            ),
            space(16),
            primary(
              'Scan to join',
              () => context.push('/scan'),
              secondary: true,
            ),
          ],
          trailing: action(
            'Session info',
            Icons.help_outline,
            () =>
                notice(context, 'Only sample devices and listeners are shown.'),
          ),
        );
    }
  }
}
