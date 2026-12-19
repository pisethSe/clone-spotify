import 'package:material_ui/material_ui.dart';

typedef PodcastEpisode = ({
  String id,
  String title,
  String date,
  String notes,
  String detail,
});
typedef PodcastShow = ({
  String id,
  String name,
  String category,
  String initials,
  Color color,
  String host,
  String description,
  List<PodcastEpisode> episodes,
});

typedef PodcastEntry = ({PodcastShow show, PodcastEpisode episode});

Iterable<PodcastShow> podcastsForNames(Iterable<String> names) sync* {
  for (final name in names) {
    final show = podcastCatalog.where((show) => show.name == name).firstOrNull;
    if (show != null) yield show;
  }
}

String formatPodcastDate(BuildContext context, String date) =>
    MaterialLocalizations.of(context).formatShortDate(DateTime.parse(date));

Iterable<PodcastShow> similarShows(String showId) sync* {
  const related = {
    'the-quiet-hour': ['small-town-signal', 'side-streets'],
    'deep-cut': ['the-long-edit', 'off-script'],
    'open-frequency': ['the-quiet-hour', 'small-town-signal'],
    'small-town-signal': ['the-quiet-hour', 'side-streets'],
    'off-script': ['the-long-edit', 'deep-cut'],
    'side-streets': ['the-quiet-hour', 'table-for-four'],
    'table-for-four': ['side-streets', 'the-quiet-hour'],
    'the-long-edit': ['deep-cut', 'off-script'],
  };
  for (final id in related[showId] ?? const <String>[]) {
    final show = podcastCatalog.where((show) => show.id == id).firstOrNull;
    if (show != null) yield show;
  }
}

const podcastCatalog = <PodcastShow>[
  (
    id: 'the-quiet-hour',
    name: 'The Quiet Hour',
    category: 'Culture',
    initials: 'QH',
    color: Color(0xFFACE1D5),
    host: 'Mira Chen',
    description: 'Mira Chen visits the people who keep ordinary places going, from neighborhood radio stations to public reading rooms. Each conversation starts with one object they would miss if it disappeared.',
    episodes: [
      (
        id: 'when-the-library-opens-late',
        title: 'When the library opens late',
        date: '2026-11-25',
        notes: 'A librarian takes Mira through the building after the daytime crowds have left. They talk about who uses the reading room at night and how a spare desk became a meeting place.',
        detail: 'The conversation ends with a look at the paper sign that started the late opening and the notes visitors have left on its back.',
      ),
      (
        id: 'the-repair-counter',
        title: 'The repair counter',
        date: '2026-11-18',
        notes: 'A watch repairer shows Mira a drawer of handwritten job tickets. The tickets lead to a conversation about patience, good tools, and getting to know a city one customer at a time.',
        detail: 'One ticket carries no phone number, only a first name and a promise to come by on Friday. Mira asks why the shop still makes room for that kind of arrangement.',
      ),
    ],
  ),
  (
    id: 'deep-cut',
    name: 'Deep Cut',
    category: 'Music',
    initials: 'DC',
    color: Color(0xFFF2DE92),
    host: 'Lena Vale',
    description: 'Lena Vale asks musicians to bring one recording they nearly left off a release. Together they trace the idea from the first voice memo to the decisions you can hear in the final mix.',
    episodes: [
      (
        id: 'the-sound-of-an-empty-room',
        title: 'The sound of an empty room',
        date: '2026-11-26',
        notes: 'Lena and engineer Niko Reed compare two takes recorded in the same studio after everyone had left. Listen for the hallway echo and the chair scrape the band decided to keep.',
        detail: 'Niko plays the original room recording beside the final mix and points out how a short pause before the first chord became part of the arrangement.',
      ),
      (
        id: 'a-chorus-on-the-last-train',
        title: 'A chorus on the last train',
        date: '2026-11-19',
        notes: 'Producer Rowan Miles reconstructs a chorus first hummed into a phone. A late train and the rhythm of its doors shaped the pulse that carried over to the finished record.',
        detail: 'Rowan brings in the rough piano take and singles out the beat that carried over from the train. The episode closes with the first line of the chorus as it sounded on the phone.',
      ),
      (
        id: 'a-bass-line-borrowed-from-a-voice-memo',
        title: 'A bass line borrowed from a voice memo',
        date: '2026-11-12',
        notes: 'Musician Imani Brooks brings a demo from her phone and traces the small accident that made the bass line worth keeping.',
        detail: 'Imani explains how she kept the timing of the voice memo while replacing its sound. She walks through the note she removed to give the vocal more space.',
      ),
    ],
  ),
  (
    id: 'open-frequency',
    name: 'Open Frequency',
    category: 'Science',
    initials: 'OF',
    color: Color(0xFFB8CEFF),
    host: 'Theo Park',
    description: 'Field researchers tell Theo Park what they measure, what their instruments miss, and how they decide whether a surprising result is worth another look.',
    episodes: [
      (
        id: 'a-map-made-of-echoes',
        title: 'A map made of echoes',
        date: '2026-11-24',
        notes: 'An acoustics researcher walks Theo through a room they mapped without a camera. They compare a clean calibration sweep with results from the room after its furniture returned.',
        detail: 'Theo asks what changes when a person walks through the room during a measurement. The researcher explains which echoes she can separate and which have to be checked a second time.',
      ),
      (
        id: 'weather-from-a-kitchen-window',
        title: 'Weather from a kitchen window',
        date: '2026-11-17',
        notes: 'A volunteer observer explains how a small weather station records a neighborhood and how she checks whether a strange reading came from the sky or the sensor.',
        detail: 'They compare the home station with a nearby reference station and mark the hours when sunshine on the wall warms the sensor.',
      ),
    ],
  ),
  (
    id: 'small-town-signal',
    name: 'Small Town Signal',
    category: 'True crime',
    initials: 'ST',
    color: Color(0xFFF0AFCB),
    host: 'Jules Hart',
    description: 'Jules Hart sorts through fictional small-town mysteries using public records, local archives, and conversations with people who remember what happened.',
    episodes: [
      (
        id: 'the-key-left-at-the-station',
        title: 'The key left at the station',
        date: '2026-11-23',
        notes: 'A lost-property ledger becomes the starting point for a fictional mystery about a key and a platform that closed decades ago.',
        detail: 'Jules reads the entry next to the key and checks it against a fictional timetable. The two records put the station\'s last day in a different order.',
      ),
      (
        id: 'a-gap-in-the-archive',
        title: 'A gap in the archive',
        date: '2026-11-16',
        notes: 'Jules follows two inconsistent dates through a fictional newspaper archive and asks what a missing issue can tell us about the people preserving it.',
        detail: 'The story turns on a handwritten index kept with the bound issues. Jules shares what the note confirms and leaves the missing date open.',
      ),
    ],
  ),
  (
    id: 'off-script',
    name: 'Off Script',
    category: 'Comedy',
    initials: 'OS',
    color: Color(0xFFF4D498),
    host: 'Remy Flores',
    description: 'Comedians bring Remy Flores a set they still think about and take apart the timing, the room, and the line they wished they had tried.',
    episodes: [
      (
        id: 'twelve-people-and-a-jukebox',
        title: 'Twelve people and a jukebox',
        date: '2026-11-22',
        notes: 'Guest Ellis Gray remembers a bar set that had to compete with an enthusiastic jukebox. Remy asks how the interruption became a second act.',
        detail: 'Ellis retells the same opening with and without the interruption. Remy asks what a performer can hear in a quiet room that would be lost in a larger one.',
      ),
      (
        id: 'the-joke-that-needed-a-chair',
        title: 'The joke that needed a chair',
        date: '2026-11-15',
        notes: 'A borrowed folding chair changes an entire routine. Remy and Ellis talk about when to commit to a physical bit and when to put the prop down.',
        detail: 'They try the routine standing up, then with the chair in its original place. The last line works only when the audience has watched Ellis try to move it.',
      ),
    ],
  ),
  (
    id: 'side-streets',
    name: 'Side Streets',
    category: 'Travel',
    initials: 'ST',
    color: Color(0xFFF5B4A3),
    host: 'Noor Bell',
    description: 'Noor Bell explores cities by walking routes that residents recommend, one errand, river path, or early-morning stop at a time.',
    episodes: [
      (
        id: 'before-the-ferry-leaves',
        title: 'Before the ferry leaves',
        date: '2026-11-21',
        notes: 'A dockworker shares the places to stop on the walk to the first ferry, including the bakery that sends its first batch out before sunrise.',
        detail: 'Noor stays on the quieter road by the water and notices which shops are already open for the ferry crew. The walk ends with breakfast at the dock.',
      ),
      (
        id: 'a-loop-around-the-old-market',
        title: 'A loop around the old market',
        date: '2026-11-14',
        notes: 'Noor follows a route drawn from memory by a stallholder. They stop at the corners where delivery vans, schoolchildren, and breakfast queues meet.',
        detail: 'The route ends behind the stalls, where the stallholder points out the lane the market used before the new street opened.',
      ),
    ],
  ),
  (
    id: 'table-for-four',
    name: 'Table for Four',
    category: 'Food',
    initials: 'TF',
    color: Color(0xFFD9E8A8),
    host: 'Sasha Lin',
    description: 'Sasha Lin cooks alongside guests and asks them to teach one dish the way they actually make it at home.',
    episodes: [
      (
        id: 'the-pantry-noodle-test',
        title: 'The pantry noodle test',
        date: '2026-11-20',
        notes: 'Two bowls start with the same noodles and end up on opposite sides of the table. Sasha compares the sauces with the cook who keeps both versions on hand.',
        detail: 'The tasting focuses on what changes when vinegar goes into the hot pan and what changes when it is added at the table.',
      ),
      (
        id: 'a-pot-of-beans-for-sunday',
        title: 'A pot of beans for Sunday',
        date: '2026-11-13',
        notes: 'A guest walks Sasha through the steps she varies depending on the beans, the weather, and who is coming over for lunch.',
        detail: 'Sasha asks which step can happen the night before. The guest finishes with the adjustment she makes when the beans have to serve one more person.',
      ),
    ],
  ),
  (
    id: 'the-long-edit',
    name: 'The Long Edit',
    category: 'Film',
    initials: 'LE',
    color: Color(0xFFD9BDFE),
    host: 'Elliot Reed',
    description: 'Editors talk Elliot Reed through the moments they reshaped at the cut. Each episode takes one scene and asks when the image, sound, and performance lined up.',
    episodes: [
      (
        id: 'cutting-around-the-silence',
        title: 'Cutting around the silence',
        date: '2026-11-24',
        notes: 'An editor describes a dinner scene that worked once they took out the score. Elliot asks what stayed audible and how the silence changed the close-up.',
        detail: 'The editor points to the sound of a glass on the table and explains how leaving it in moved the scene\'s attention to the character who stays quiet.',
      ),
      (
        id: 'the-opening-that-moved-to-the-end',
        title: 'The opening that moved to the end',
        date: '2026-11-17',
        notes: 'A director and editor revisit an early cut and explain how moving the first shot changed what the audience already knew.',
        detail: 'They describe the cut that used to follow the shot and trace how putting it last gives a small gesture a different meaning.',
      ),
    ],
  ),
];
