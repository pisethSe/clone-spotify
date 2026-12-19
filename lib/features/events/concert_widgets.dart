import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import 'concerts.dart';

class ConcertScaffold extends StatelessWidget {
  const ConcertScaffold(
    this.title, {
    super.key,
    required this.children,
    this.action,
    this.tinted = false,
    this.scrollKey,
  });
  final String title;
  final List<Widget> children;
  final Widget? action;
  final bool tinted;
  final Key? scrollKey;
  @override
  Widget build(BuildContext context) {
    const tint = Color(0xff3a284b);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: tinted ? tint : null,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(title),
        actions: [?action],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: tinted
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [tint, SidewaveColors.canvas],
                  stops: [0, .46],
                )
              : null,
        ),
        child: ListView(
          key: scrollKey,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          children: children,
        ),
      ),
    );
  }
}

class ConcertHeading extends StatelessWidget {
  const ConcertHeading(this.label, {super.key, this.size = 21});
  final String label;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(
        label,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: -.55,
        ),
      ),
    ),
  );
}

class ShowPoster extends StatelessWidget {
  const ShowPoster(this.show, {super.key, this.large = false});
  final Concert show;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final artist = show.artist;
    final color = artist.color;
    final artwork = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final discStart = width * (large ? .51 : .56);
        final size = (width * (large ? .74 : .61)).clamp(
          202.0,
          large ? 300.0 : 250.0,
        );
        return Container(
          height: large ? 238 : 175,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color, Color.lerp(color, const Color(0xff775784), .88)!],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                left: discStart,
                top: large ? 28 : 10,
                child: SizedBox.square(
                  dimension: size,
                  child: ClipOval(
                    child: Transform.scale(
                      scale: 1.24,
                      child: RecordArt(color: color, rotation: -.35),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    16,
                    width - discStart + 7,
                    18,
                  ),
                  child: DefaultTextStyle(
                    style: const TextStyle(
                      color: SidewaveColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${show.weekday.substring(0, 3)}  /  ${show.shortDate}'
                                .toUpperCase(),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                artist.name.replaceFirst(' ', '\n'),
                                style: TextStyle(
                                  fontSize: large ? 37 : 33,
                                  letterSpacing: -1.2,
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                ),
                              ),
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            show.venue.title,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (large) return ExcludeSemantics(child: artwork);
    return Semantics(
      button: true,
      label: 'View ${artist.name} at ${show.venue.title}, ${show.shortDate}',
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push(show.link),
        child: ExcludeSemantics(child: artwork),
      ),
    );
  }
}

class ShowRow extends ConsumerWidget {
  const ShowRow(this.show, {super.key, this.showCity = false});
  final Concert show;
  final bool showCity;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(
      savedEventsProvider.select((s) => s.contains(show.id)),
    );
    final name = show.artist.name;
    final detail = showCity
        ? show.venue.city
        : '${show.weekday.substring(0, 3)} 8 PM';
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.push(show.link),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 55,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: SidewaveColors.panel,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          show.monthName.substring(0, 3).toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            color: show.artist.color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          show.day.toString().padLeft(2, '0'),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${show.venue.title} · $detail',
                          style: const TextStyle(
                            fontSize: 14,
                            color: SidewaveColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: '${saved ? 'Remove' : 'Save'} $name · ${show.shortDate}',
          isSelected: saved,
          selectedIcon: const Icon(
            Icons.check_circle_outline_rounded,
            color: SidewaveColors.highlight,
          ),
          icon: const Icon(Icons.bookmark_border_rounded),
          onPressed: () => ref.read(savedEventsProvider.notifier).toggle(show),
        ),
      ],
    );
  }
}

class EventEmpty extends StatelessWidget {
  const EventEmpty({super.key, required this.saved, required this.onBrowse});
  final bool saved;
  final VoidCallback onBrowse;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 62),
    child: Column(
      children: [
        CircleAvatar(
          radius: 42,
          backgroundColor: SidewaveColors.panel,
          child: Icon(
            saved ? Icons.bookmark_outline : Icons.confirmation_number_outlined,
            size: 39,
            color: SidewaveColors.highlight,
          ),
        ),
        const SizedBox(height: 26),
        Text(
          saved ? 'No saved events' : 'No shows here yet',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 20),
        Text(
          saved
              ? 'Tap the bookmark on a show to keep it here.'
              : 'Try another city or browse all artists.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: SidewaveColors.muted, fontSize: 15),
        ),
        const SizedBox(height: 36),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onBrowse,
            child: Text(saved ? 'Browse live events' : 'Show all events'),
          ),
        ),
      ],
    ),
  );
}
