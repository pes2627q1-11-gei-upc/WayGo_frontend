import '../models/map_place.dart';

abstract interface class MapPlaceSearch {
  Future<List<MapPlace>> search(String query);
}
