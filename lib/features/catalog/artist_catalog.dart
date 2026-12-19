import 'package:material_ui/material_ui.dart';

typedef Artist = ({
  String id,
  String name,
  String genre,
  String initials,
  Color color,
  String bio,
});

Iterable<Artist> artistsForNames(
  Iterable<String> names,
  List<Artist> available,
) sync* {
  for (final name in names) {
    final artist = available.where((artist) => artist.name == name).firstOrNull;
    if (artist != null) yield artist;
  }
}

const artistCatalog = <Artist>[
  (
    id: 'nova-lane',
    name: 'Nova Lane',
    genre: 'Dream pop',
    initials: 'NL',
    color: Color(0xFFD9BDFE),
    bio: 'Nova Lane writes dream pop with hazy synth tones and unhurried melodies. Violet Skies introduces the soft-focus sound of the project.',
  ),
  (
    id: 'orchard-vale',
    name: 'Orchard Vale',
    genre: 'Indie folk',
    initials: 'OV',
    color: Color(0xFFF4D498),
    bio: 'Orchard Vale makes indie folk about long drives and familiar places. The Long Way is a song about taking time to find the right words.',
  ),
  (
    id: 'saint-static',
    name: 'Saint Static',
    genre: 'Hip-hop',
    initials: 'SS',
    color: Color(0xFFF0AFCB),
    bio: 'Saint Static builds hip-hop around spare drum patterns and late-night sketches. Night Service takes its name from the last buses running across town.',
  ),
  (
    id: 'mare-sol',
    name: 'Maré Sol',
    genre: 'R&B',
    initials: 'MS',
    color: Color(0xFFD9E8A8),
    bio: 'Maré Sol makes mellow R&B with an ear for space and rhythm. Soft Tides began with a chord progression the artist kept returning to after sundown.',
  ),
  (
    id: 'violet-relay',
    name: 'Violet Relay',
    genre: 'Electronic',
    initials: 'VR',
    color: Color(0xFFB8CEFF),
    bio: 'Violet Relay makes electronic music from repeating patterns that shift a little at a time. Glass Hours started as two loops played at different speeds.',
  ),
  (
    id: 'west-of-arden',
    name: 'West of Arden',
    genre: 'Alt rock',
    initials: 'WA',
    color: Color(0xFFF5B4A3),
    bio: 'West of Arden writes alternative rock about places that change while you are away. After the Bridge takes its title from a shortcut that became the long way home.',
  ),
  (
    id: 'olive-coast',
    name: 'Olive Coast',
    genre: 'Jazz',
    initials: 'OC',
    color: Color(0xFFF2DE92),
    bio: 'Olive Coast is a small jazz project built around short melodies and room to improvise. Blue Hour was written with the quiet first set of an evening in mind.',
  ),
  (
    id: 'june-harbor',
    name: 'June Harbor',
    genre: 'Ambient',
    initials: 'JH',
    color: Color(0xFFACE1D5),
    bio: 'June Harbor makes ambient pieces that leave room for the sounds around you. Open Window is a study in holding a note long enough to hear it change.',
  ),
];
