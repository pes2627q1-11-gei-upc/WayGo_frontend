import 'package:flutter/foundation.dart';

import '../../domain/adapters/map_places.dart';
import '../../domain/models/map_place.dart';

enum MapLoadState { loading, ready, empty, error }

enum PlaceDetailsState { idle, loading, ready, notFound, error }

// Controla los estados visibles; el repositorio se puede cambiar al conectar el backend.
class MapBloc extends ChangeNotifier {
  MapBloc(this.mapPlaces);

  final MapPlaces mapPlaces;
  final Set<PlaceKind> selectedKinds = {};
  bool fastDcOnly = false;
  bool availableOnly = false;
  List<MapPlace> loadedPlaces = const [];
  List<MapPlace> places = const [];
  MapLoadState mapState = MapLoadState.loading;
  MapPlace? selectedPlace;
  MapPlace? selectedDetails;
  PlaceDetailsState detailsState = PlaceDetailsState.idle;

  int _mapRequest = 0;
  int _detailsRequest = 0;
  bool _disposed = false;
  bool _hasLoaded = false;

  bool isKindSelected(PlaceKind kind) {
    return selectedKinds.contains(kind);
  }

  void toggleKind(PlaceKind kind) {
    if (!selectedKinds.remove(kind)) {
      selectedKinds.add(kind);
    }
    applyFilters();
  }

  void toggleFastDc() {
    fastDcOnly = !fastDcOnly;
    applyFilters();
  }

  void toggleAvailable() {
    availableOnly = !availableOnly;
    applyFilters();
  }

  void applyFilters() {
    updateVisiblePlaces();

    final selected = selectedPlace;
    if (selected != null && !matchesFilters(selected)) {
      clearSelection();
      return;
    }
    _notify();
  }

  void clearKindFilters() {
    if (selectedKinds.isEmpty) return;
    selectedKinds.clear();
    updateVisiblePlaces();
    _notify();
  }

  bool matchesFilters(MapPlace place) {
    final matchesKind =
        selectedKinds.isEmpty || selectedKinds.contains(place.kind);
    final matchesFastDc = !fastDcOnly || place.isFastDc;
    final matchesAvailability = !availableOnly || place.hasAvailability;
    return matchesKind && matchesFastDc && matchesAvailability;
  }

  void updateVisiblePlaces() {
    final List<MapPlace> visiblePlaces = [];

    for (final place in loadedPlaces) {
      if (matchesFilters(place)) {
        visiblePlaces.add(place);
      }
    }

    places = visiblePlaces;

    if (mapState == MapLoadState.loading || mapState == MapLoadState.error) {
      return;
    }

    if (places.isEmpty) {
      mapState = MapLoadState.empty;
    } else {
      mapState = MapLoadState.ready;
    }
  }

  Future<void> loadPlaces(MapViewport viewport) async {
    final request = ++_mapRequest;
    // Conservamos los puntos y la ficha durante las actualizaciones del mapa.
    if (!_hasLoaded) {
      mapState = MapLoadState.loading;
      _notify();
    }

    try {
      final result = await mapPlaces.getPlaces(viewport);
      if (_disposed || request != _mapRequest) return;
      loadedPlaces = List.unmodifiable(result);
      mapState = MapLoadState.ready;
      updateVisiblePlaces();
    } catch (_) {
      if (_disposed || request != _mapRequest) return;
      mapState = MapLoadState.error;
    }
    _hasLoaded = true;
    _notify();
  }

  Future<void> selectPlace(MapPlace place) async {
    final request = ++_detailsRequest;
    selectedPlace = place;
    selectedDetails = null;
    detailsState = PlaceDetailsState.loading;
    _notify();

    try {
      final result = await mapPlaces.getPlace(place);
      if (_disposed || request != _detailsRequest) return;
      // Nunca mostramos la ficha de otro marcador por una respuesta tardía.
      if (result == null ||
          result.id != place.id ||
          result.kind != place.kind) {
        detailsState = PlaceDetailsState.notFound;
      } else {
        selectedDetails = result;
        detailsState = PlaceDetailsState.ready;
      }
    } catch (_) {
      if (_disposed || request != _detailsRequest) return;
      detailsState = PlaceDetailsState.error;
    }
    _notify();
  }

  Future<void> retryDetails() async {
    final place = selectedPlace;
    if (place != null) await selectPlace(place);
  }

  void clearSelection() {
    ++_detailsRequest;
    selectedPlace = null;
    selectedDetails = null;
    detailsState = PlaceDetailsState.idle;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
