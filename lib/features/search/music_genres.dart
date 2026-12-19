import '../catalog/catalog.dart';

String genreSlug(String genre) =>
    genre.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

Map<String, List<Release>> groupByGenre(List<Release> catalog) {
  final groups = <String, List<Release>>{};
  for (final release in catalog) {
    (groups[genreSlug(release.genre)] ??= []).add(release);
  }
  return Map.unmodifiable({
    for (final entry in groups.entries)
      entry.key: List<Release>.unmodifiable(entry.value),
  });
}
