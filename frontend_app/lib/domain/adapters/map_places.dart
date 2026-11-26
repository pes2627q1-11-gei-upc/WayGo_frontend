import '../models/map_filters.dart';
import '../models/map_place.dart';

// El mapa depende de este contrato, no de una API concreta.
abstract class MapPlaces {
  Future<List<MapPlace>> getPlaces(MapViewport viewport);
  Future<MapPlace?> getPlace(MapPlace place);
}

abstract interface class FilteredMapPlaces implements MapPlaces {
  Future<List<MapConnector>> getChargerTypes();

  @override
  Future<List<MapPlace>> getPlaces(
    MapViewport viewport, {
    MapFilters filters = const MapFilters(),
  });
}

// Orden del bbox exigido por la API: oeste, sur, este, norte.
class MapViewport {
  const MapViewport(this.west, this.south, this.east, this.north);

  final double west;
  final double south;
  final double east;
  final double north;

  String get bbox => '$west,$south,$east,$north';
}
