import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../onboarding/listening_preferences.dart';
import 'concerts.dart';
import 'concert_widgets.dart';

class LiveEvents extends ConsumerStatefulWidget {
  const LiveEvents({super.key});
  static const path = '/search/events';
  @override
  ConsumerState<LiveEvents> createState() => _LiveEventsState();
}

class _LiveEventsState extends ConsumerState<LiveEvents> {
  String city = Venue.echo.city;
  String filter = 'All';

  Future<void> chooseCity() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: SidewaveColors.panel,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 20),
          children: [
            ListTile(
              title: const Text(
                'Choose a city',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
              ),
              trailing: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            for (final value in Venue.values.map((v) => v.city).toSet())
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(value),
                selected: value == city,
                trailing: value == city ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) setState(() => city = selected);
  }

  @override
  Widget build(BuildContext context) {
    final follows = ref.watch(listeningPreferencesProvider).artists;
    final filtered = concerts
        .where(
          (s) =>
              s.venue.city == city &&
              switch (filter) {
                'All' => true,
                'Following' => follows.contains(s.artist.name),
                _ => s.monthName == filter,
              },
        )
        .toList();
    return ConcertScaffold(
      'Live events',
      tinted: true,
      scrollKey: ValueKey((city, filter)),
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Calendar',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => context.push('/calendar'),
          ),
          IconButton(
            tooltip: 'Saved events',
            icon: const Icon(Icons.bookmark_outline),
            onPressed: () => context.push('${LiveEvents.path}/saved'),
          ),
        ],
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: chooseCity,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_outlined, size: 20),
                const SizedBox(width: 5),
                Text(
                  city,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Icon(Icons.expand_more),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final value in const [
                'All',
                'January',
                'February',
                'Following',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 9,
                    ),
                    visualDensity: VisualDensity.standard,
                    showCheckmark: false,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                    label: Text(value),
                    selected: filter == value,
                    onSelected: (_) => setState(() => filter = value),
                  ),
                ),
            ],
          ),
        ),
        if (filtered.isEmpty)
          EventEmpty(
            saved: false,
            onBrowse: () => setState(() => filter = 'All'),
          )
        else ...[
          const SizedBox(height: 18),
          ShowPoster(filtered.first),
          const ConcertHeading('Upcoming shows'),
          for (final show in filtered) ShowRow(show),
        ],
      ],
    );
  }
}

class SavedEventsPage extends ConsumerWidget {
  const SavedEventsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(savedEventsProvider);
    final groups = <String, List<Concert>>{};
    for (final show in concerts.where((s) => ids.contains(s.id))) {
      (groups['${show.monthName} ${show.date.year}'] ??= []).add(show);
    }
    return ConcertScaffold(
      'Saved events',
      children: [
        if (groups.isEmpty)
          EventEmpty(
            saved: true,
            onBrowse: () =>
                context.canPop() ? context.pop() : context.go(LiveEvents.path),
          ),
        for (final group in groups.entries) ...[
          ConcertHeading(group.key),
          for (final show in group.value) ShowRow(show, showCity: true),
        ],
      ],
    );
  }
}
