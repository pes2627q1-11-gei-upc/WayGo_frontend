import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/adapters/map_places.dart';
import '../../domain/models/map_filters.dart';
import '../../domain/models/map_place.dart';
import '../../domain/models/vehicle.dart';

enum MapLoadState { loading, ready, empty, error }

enum PlaceDetailsState { idle, loading, ready, notFound, error }

// Controla los estados visibles; el repositorio se puede cambiar al conectar el backend.
class MapBloc extends ChangeNotifier {
  MapBloc(this.mapPlaces);

  final MapPlaces mapPlaces;
  final Set<PlaceKind> selectedKinds = {};
  bool fastDcOnly = false;
  bool availableOnly = false;
  ChargingMapFilters chargingFilters = const ChargingMapFilters();
  BikeMapFilters bikeFilters = const BikeMapFilters();
  Vehicle? activeVehicle;
  bool useActiveVehicle = false;
  List<MapPlace> places = const [];
  MapLoadState mapState = MapLoadState.loading;
  MapPlace? selectedPlace;
  MapPlace? selectedDetails;
  PlaceDetailsState detailsState = PlaceDetailsState.idle;

  int mapRequest = 0;
  int detailsRequest = 0;
  bool disposed = false;
  bool hasLoaded = false;
  MapViewport? viewport;

  bool get supportsFilters {
    return mapPlaces is FilteredMapPlaces;
  }

  bool get hasAdvancedFilters {
    return chargingFilters.isActive || bikeFilters.isActive || useActiveVehicle;
  }

  bool get canUseFastDc {
    return !useActiveVehicle || activeVehicle?.specs.supportsDc == true;
  }

  MapFilters get filters {
    return MapFilters(
      kinds: Set.unmodifiable(selectedKinds),
      fastDcOnly: fastDcOnly,
      availableOnly: availableOnly,
      charging: chargingFilters,
      bikes: bikeFilters,
      vehicle: useActiveVehicle ? activeVehicle?.specs : null,
    );
  }

  bool isKindSelected(PlaceKind kind) {
    return selectedKinds.contains(kind);
  }

  void toggleKind(PlaceKind kind) {
    if (useActiveVehicle && kind == PlaceKind.bikeStation) return;
    if (!selectedKinds.remove(kind)) {
      selectedKinds.add(kind);
    }
    reloadFilters();
  }

  void toggleFastDc() {
    if (!canUseFastDc) return;
    fastDcOnly = !fastDcOnly;
    reloadFilters();
  }

  void toggleAvailable() {
    availableOnly = !availableOnly;
    reloadFilters();
  }

  bool get canUseActiveVehicle {
    final specs = activeVehicle?.specs;
    return specs != null && (specs.supportsAc || specs.supportsDc);
  }

  void setActiveVehicle(Vehicle? vehicle) {
    final wasFilteringByVehicle = useActiveVehicle;
    activeVehicle = vehicle;
    if (!canUseActiveVehicle) {
      useActiveVehicle = false;
    }
    if (!canUseFastDc) fastDcOnly = false;
    if (wasFilteringByVehicle) {
      reloadFilters();
    } else {
      notifyIfActive();
    }
  }

  void setAdvancedFilters({
    required ChargingMapFilters charging,
    required BikeMapFilters bikes,
    required bool withActiveVehicle,
  }) {
    chargingFilters = charging;
    useActiveVehicle = withActiveVehicle && canUseActiveVehicle;
    bikeFilters = useActiveVehicle ? const BikeMapFilters() : bikes;
    if (useActiveVehicle) selectedKinds.remove(PlaceKind.bikeStation);
    if (!canUseFastDc) fastDcOnly = false;
    reloadFilters();
  }

  Future<List<MapConnector>> getChargerTypes() async {
    final source = mapPlaces;
    if (source is FilteredMapPlaces) {
      return source.getChargerTypes();
    }
    return [];
  }

  void reloadFilters() {
    final currentViewport = viewport;
    if (currentViewport == null) {
      notifyIfActive();
      return;
    }
    // Los marcadores anteriores pertenecen a otra selección de filtros.
    places = const [];
    hasLoaded = false;
    ++detailsRequest;
    selectedPlace = null;
    selectedDetails = null;
    detailsState = PlaceDetailsState.idle;
    unawaited(loadPlaces(currentViewport));
  }

  void clearFilters() {
    if (!filters.isActive) return;
    selectedKinds.clear();
    fastDcOnly = false;
    availableOnly = false;
    chargingFilters = const ChargingMapFilters();
    bikeFilters = const BikeMapFilters();
    useActiveVehicle = false;
    reloadFilters();
  }

  Future<void> loadPlaces(MapViewport viewport) async {
    this.viewport = viewport;
    final request = ++mapRequest;
    // Conservamos los puntos y la ficha durante las actualizaciones del mapa.
    if (!hasLoaded) {
      mapState = MapLoadState.loading;
      notifyIfActive();
    }

    try {
      final source = mapPlaces;
      final List<MapPlace> result;
      if (source is FilteredMapPlaces) {
        result = await source.getPlaces(viewport, filters: filters);
      } else {
        result = await source.getPlaces(viewport);
      }
      if (disposed || request != mapRequest || this.viewport != viewport) {
        return;
      }
      places = List.unmodifiable(result);
      mapState = places.isEmpty ? MapLoadState.empty : MapLoadState.ready;
    } catch (_) {
      if (disposed || request != mapRequest || this.viewport != viewport) {
        return;
      }
      mapState = MapLoadState.error;
    }
    hasLoaded = true;
    notifyIfActive();
  }

  Future<void> selectPlace(MapPlace place) async {
    final request = ++detailsRequest;
    selectedPlace = place;
    selectedDetails = null;
    detailsState = PlaceDetailsState.loading;
    notifyIfActive();

    try {
      final result = await mapPlaces.getPlace(place);
      if (disposed || request != detailsRequest) return;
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
      if (disposed || request != detailsRequest) return;
      detailsState = PlaceDetailsState.error;
    }
    notifyIfActive();
  }

  Future<void> retryDetails() async {
    final place = selectedPlace;
    if (place != null) await selectPlace(place);
  }

  void clearSelection() {
    ++detailsRequest;
    selectedPlace = null;
    selectedDetails = null;
    detailsState = PlaceDetailsState.idle;
    notifyIfActive();
  }

  void notifyIfActive() {
    if (!disposed) notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}
