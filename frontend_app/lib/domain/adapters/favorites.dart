import '../models/map_place.dart';

// Operaciones de favoritos independientes de la fuente de datos.
abstract interface class Favorites {
  Future<List<MapPlace>> list();
  Future<void> save(MapPlace place);
  Future<void> remove(MapPlace place);
}

String favoriteKey(MapPlace place) => '${place.kind.name}:${place.id}';

class FavoritesException implements Exception {
  const FavoritesException(this.message);
  final String message;
  @override
  String toString() => message;
}
