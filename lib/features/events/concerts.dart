import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/local_store.dart';
import '../catalog/artist_catalog.dart';

enum Venue {
  echo('Echo Hall', 'San Francisco', 'Mission District'),
  prism('The Prism', 'San Francisco', 'SoMa'),
  cedar('Cedar Room', 'San Francisco', 'Hayes Valley'),
  fox('Fox Theater', 'Oakland', 'Uptown'),
  lake('Lakeside Stage', 'Oakland', 'Lake Merritt'),
  garden('Garden Pavilion', 'San Jose', 'Downtown');

  const Venue(this.title, this.city, this.district);
  final String title, city, district;
}

class Concert {
  const Concert(this.id, this.artistId, this.venue, this.month, this.day);
  final String id, artistId;
  final Venue venue;
  final int month, day;
  Artist get artist => artistCatalog.firstWhere((a) => a.id == artistId);
  DateTime get date => DateTime.utc(2027, month, day);
  String get weekday => const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][date.weekday - 1];
  String get monthName => const ['January', 'February'][month - 1];
  String get shortDate => '${monthName.substring(0, 3)} $day';
  String get fullDate => '$weekday, $monthName $day, ${date.year}';
  String get link => '/search/events/$id';
}

// Local tour dates for the interface preview, in chronological order.
const concerts = [
  Concert('nova-echo', 'nova-lane', Venue.echo, 1, 15),
  Concert('violet-prism', 'violet-relay', Venue.prism, 1, 16),
  Concert('orchard-cedar', 'orchard-vale', Venue.cedar, 1, 22),
  Concert('saint-fox', 'saint-static', Venue.fox, 1, 23),
  Concert('olive-garden', 'olive-coast', Venue.garden, 1, 30),
  Concert('mare-echo', 'mare-sol', Venue.echo, 2, 6),
  Concert('june-cedar', 'june-harbor', Venue.cedar, 2, 12),
  Concert('arden-lake', 'west-of-arden', Venue.lake, 2, 13),
  Concert('nova-fox', 'nova-lane', Venue.fox, 2, 19),
  Concert('violet-garden', 'violet-relay', Venue.garden, 2, 20),
];

final savedEventsProvider = NotifierProvider<SavedEvents, Set<String>>(
  SavedEvents.new,
);

class SavedEvents extends Notifier<Set<String>> {
  static const _key = 'sidewave.events.v1';
  @override
  Set<String> build() {
    final data = ref.read(localStoreProvider).read(_key);
    return {
      if (data is List)
        for (final show in concerts)
          if (data.contains(show.id)) show.id,
    };
  }

  void toggle(Concert show) {
    final next = {...state};
    if (!next.add(show.id)) next.remove(show.id);
    state = Set.unmodifiable(next);
    ref.read(localStoreProvider).write(_key, state.toList());
  }
}
