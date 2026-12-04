import '../adapters/map_place_search.dart';
import '../models/map_place.dart';

class SearchMapPlaces {
  const SearchMapPlaces(this.repository);

  static const minQueryLength = 3;
  final MapPlaceSearch repository;

  static bool canSearch(String query) =>
      query.trim().runes.length >= minQueryLength;

  Future<List<MapPlace>> execute(String query) async {
    if (!canSearch(query)) return const [];
    return repository.search(query.trim());
  }
}
