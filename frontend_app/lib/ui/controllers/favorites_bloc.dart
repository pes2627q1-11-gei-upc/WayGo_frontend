import 'package:flutter/foundation.dart';

import '../../domain/adapters/favorites.dart';
import '../../domain/models/map_place.dart';

class FavoritesBloc extends ChangeNotifier {
  FavoritesBloc(this.source);
  final Favorites source;
  List<MapPlace> places = const [];
  bool loading = false;
  bool initialized = false;
  bool busy = false;
  String? error;
  bool _disposed = false;
  bool contains(MapPlace place) =>
      places.any((p) => favoriteKey(p) == favoriteKey(place));
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void updatePlace(MapPlace place) {
    if (_disposed || !contains(place)) return;
    // Conserva el orden y no recupera favoritos que ya se han eliminado.
    places = [
      for (final saved in places)
        if (favoriteKey(saved) == favoriteKey(place)) place else saved,
    ];
    _notify();
  }

  Future<void> load() async {
    if (loading || busy) return;
    loading = true;
    error = null;
    _notify();
    try {
      places = await source.list();
      initialized = true;
    } on FavoritesException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'No se pudieron cargar los favoritos. Inténtalo de nuevo.';
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<bool> setFavorite(MapPlace place, bool saved) async {
    if (loading || busy) return false;
    busy = true;
    error = null;
    _notify();
    try {
      if (saved) {
        await source.save(place);
      } else {
        await source.remove(place);
      }
      // Actualización tras confirmación; si falla se conserva el estado anterior.
      places = saved
          ? [
              place,
              for (final p in places)
                if (favoriteKey(p) != favoriteKey(place)) p,
            ]
          : [
              for (final p in places)
                if (favoriteKey(p) != favoriteKey(place)) p,
            ];
      return true;
    } on FavoritesException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = saved
          ? 'No se pudo guardar el favorito. Inténtalo de nuevo.'
          : 'No se pudo quitar el favorito. Inténtalo de nuevo.';
      return false;
    } finally {
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
