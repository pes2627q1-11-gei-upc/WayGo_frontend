import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/api_map_places_impl.dart';
import '../../data/repositories/api_availability_alerts.dart';
import '../../data/repositories/session_store.dart';
import '../../data/repositories/demo_map_places_impl.dart';
import '../../data/repositories/geolocator_device_location_impl.dart';
import '../../data/repositories/user_info_impl.dart';
import '../../domain/adapters/device_location.dart';
import '../../domain/adapters/map_places.dart';
import '../../domain/adapters/vehicles.dart';
import '../navigation/map_route_observer.dart';
import '../navigation/place_link.dart';
import '../../domain/models/map_place.dart';
import '../../domain/models/availability_alert.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/map_bloc.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/common/vehicle_brand_logo.dart';
import '../widgets/map_filters_sheet.dart';
import '../widgets/map_place_marker.dart';
import '../widgets/map_widgets.dart';
import 'consultar_perfil.dart';
import 'place_details_screen.dart';
import 'availability_notifications_screen.dart';
import 'favorites_screen.dart';
import 'vehicles_screen.dart';
import '../../data/repositories/api_vehicles_impl.dart';
import '../../domain/models/vehicle.dart';

const _darkGreen = Color(0xFF174C3A);
const _brightGreen = Color(0xFF47AC3A);

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.accessToken,
    this.refreshToken,
    this.baseUrl,
    this.mapPlaces,
    this.deviceLocation,
    this.vehiclesSource,
    this.availabilityAlertsLoader,
    this.isGuest = false,
  });

  final String? accessToken;
  final String? refreshToken;
  final Uri? baseUrl;
  final MapPlaces? mapPlaces;
  final DeviceLocation? deviceLocation;
  final Vehicles? vehiclesSource;
  final AvailabilityAlertsLoader? availabilityAlertsLoader;
  final bool isGuest;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with RouteAware {
  static const maxMapZoom = 18.0;
  static const _viewportRefreshDelay = Duration(milliseconds: 280);

  late final MapBloc _bloc;
  late final MapPlaces _source;
  late final DeviceLocation _locationSource;
  final MapController _mapController = MapController();
  LatLng? _currentLocation;
  bool _isLocating = false;
  bool _hasInteractedWithMap = false;
  bool _showLocationWarning = false;
  Timer? _locationWarningTimer;
  bool _hasMapGesture = false;
  MapViewport _viewport = const MapViewport(2.12, 41.38, 2.20, 41.42);
  Timer? _viewportTimer;
  int _vehicleRequest = 0;
  int _placeLinkRequest = 0;

  bool _receivePlaceLink(PlaceLink link) {
    final route = ModalRoute.of(context);
    if (!mounted || route?.isActive != true) return false;
    unawaited(_openPlaceLink(link, route!));
    return true;
  }

  Future<void> _openPlaceLink(PlaceLink link, ModalRoute<dynamic> mapRoute) async {
    final request = ++_placeLinkRequest;
    final api = ApiMapPlacesImpl(baseUrl: _effectiveBaseUrl);
    String? error;
    try {
      final place = await api.getById(link.id, link.type.kind);
      if (!mounted || request != _placeLinkRequest || !mapRoute.isActive) return;
      final resolved = place == null ? null : PlaceLink.fromPlace(place);
      if (place != null && resolved?.type == link.type && resolved?.id == link.id) {
        Navigator.of(context).popUntil((route) => route == mapRoute);
        unawaited(_showDetails(place));
      } else {
        error = 'El lugar del enlace ya no está disponible.';
      }
    } catch (_) {
      error = 'No se pudo cargar el lugar del enlace. Inténtalo de nuevo.';
    } finally {
      api.dispose();
    }
    if (error != null && mounted && request == _placeLinkRequest && mapRoute.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<List<AvailabilityAlert>> _loadAvailabilityAlerts() async {
    final custom = widget.availabilityAlertsLoader;
    if (custom != null) return custom();
    final api = ApiAvailabilityAlerts(
      baseUrl: _effectiveBaseUrl,
      accessToken: widget.accessToken ?? '',
      isGuest: widget.isGuest,
    );
    try {
      return (await api.list()).map(AvailabilityAlert.pending).toList();
    } finally {
      api.dispose();
    }
  }

  Future<void> _deleteAvailabilityAlert(PendingAvailabilityAlert alert) async {
    final api = ApiAvailabilityAlerts(
      baseUrl: _effectiveBaseUrl,
      accessToken: widget.accessToken ?? '',
      isGuest: widget.isGuest,
    );
    try {
      await api.delete(alert.id);
    } finally {
      api.dispose();
    }
  }

  Future<void> _deleteStationAlert(MapPlace place) async {
    if (widget.availabilityAlertsLoader == null) {
      final api = ApiAvailabilityAlerts(
        baseUrl: _effectiveBaseUrl,
        accessToken: widget.accessToken ?? '',
        isGuest: widget.isGuest,
      );
      try {
        await api.deleteForPlace(place);
      } finally {
        api.dispose();
      }
      return;
    }
    final alerts = await _loadAvailabilityAlerts();
    for (final alert in alerts) {
      final reference = alert.reference;
      if (reference != null && reference.matchesPlace(place)) {
        await _deleteAvailabilityAlert(reference);
        return;
      }
    }
  }

  void _openPendingAlert() {
    if (!mounted ||
        widget.isGuest ||
        widget.accessToken?.isNotEmpty != true ||
        _openingAlertStation) {
      return;
    }
    final alert = AvailabilityAlertEvents.instance.takePending();
    if (alert != null) _openAlertStation(alert);
  }

  bool _openingAlertStation = false;

  Future<void> _openAlertStation(PendingAvailabilityAlert alert) async {
    if (_openingAlertStation) return;
    _openingAlertStation = true;
    final session = SessionStore.instance.session;
    final api = ApiMapPlacesImpl(baseUrl: _effectiveBaseUrl);
    try {
      final station = await api.getById(
        alert.pointId,
        alert.kind == 'bike' ? PlaceKind.bikeStation : PlaceKind.charger,
      );
      if (!mounted || SessionStore.instance.session != session) return;
      if (station == null) throw StateError('Estación no disponible');
      await _showDetails(station);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir la estación. Inténtalo de nuevo.'),
          ),
        );
      }
    } finally {
      api.dispose();
      _openingAlertStation = false;
      if (mounted) _openPendingAlert();
    }
  }

  bool get _demoData => _source is DemoMapPlacesImpl;

  void _reload() {
    _viewportTimer?.cancel();
    _bloc.loadPlaces(_viewport);
  }

  void _refreshMap() {
    _onMapInteraction();
    _reload();
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (!hasGesture) return;
    _onMapInteraction();
    _hasMapGesture = true;
    updateViewport(camera);
    _viewportTimer = Timer(_viewportRefreshDelay, _reload);
  }

  void updateViewport(MapCamera camera) {
    final bounds = camera.visibleBounds;
    _viewport = MapViewport(
      bounds.southWest.longitude,
      bounds.southWest.latitude,
      bounds.northEast.longitude,
      bounds.northEast.latitude,
    );
    _bloc.viewport = _viewport;
    _viewportTimer?.cancel();
  }

  @override
  void initState() {
    super.initState();
    _source =
        widget.mapPlaces ??
        ApiMapPlacesImpl(
          baseUrl:
              widget.baseUrl ??
              Uri.parse(
                const String.fromEnvironment(
                  'WAYGO_API_BASE_URL',
                  defaultValue: 'http://localhost:8080',
                ),
              ),
        );
    _locationSource = widget.deviceLocation ?? GeolocatorDeviceLocationImpl();
    _bloc = MapBloc(_source);
    _bloc.addListener(_refresh);
    _loadActiveVehicle();
    AvailabilityAlertEvents.instance.addListener(_openPendingAlert);
    placeLinks.attach(_receivePlaceLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPendingAlert());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      mapRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    // También se ejecuta si Perfil se ha reemplazado por Vehículos.
    _loadActiveVehicle();
  }

  Uri get _effectiveBaseUrl =>
      widget.baseUrl ??
      Uri.parse(
        const String.fromEnvironment(
          'WAYGO_API_BASE_URL',
          defaultValue: 'http://localhost:8080',
        ),
      );

  Future<void> _loadActiveVehicle() async {
    if (widget.isGuest ||
        (widget.vehiclesSource == null &&
            widget.accessToken?.isNotEmpty != true)) {
      return;
    }
    final request = ++_vehicleRequest;
    final source =
        widget.vehiclesSource ??
        ApiVehiclesImpl(
          baseUrl: _effectiveBaseUrl,
          accessToken: widget.accessToken ?? '',
        );
    try {
      final vehicles = await source.list();
      Vehicle? selected;
      for (final vehicle in vehicles) {
        if (vehicle.active) {
          selected = vehicle;
          break;
        }
      }
      if (mounted && request == _vehicleRequest) {
        _bloc.setActiveVehicle(selected);
      }
    } catch (_) {
      // Un fallo de vehículos no impide utilizar el mapa.
    } finally {
      if (widget.vehiclesSource == null && source is ApiVehiclesImpl) {
        source.dispose();
      }
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    placeLinks.detach(_receivePlaceLink);
    AvailabilityAlertEvents.instance.removeListener(_openPendingAlert);
    mapRouteObserver.unsubscribe(this);
    _viewportTimer?.cancel();
    _locationWarningTimer?.cancel();
    _bloc.removeListener(_refresh);
    _bloc.dispose();
    _mapController.dispose();
    if (_source case ApiMapPlacesImpl api) api.dispose();
    super.dispose();
  }

  Future<void> _locate({bool initial = false}) async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    try {
      final location = await _locationSource.currentPosition();
      if (!mounted) return;
      _locationWarningTimer?.cancel();
      setState(() {
        _currentLocation = location;
        _showLocationWarning = false;
      });
      // Una respuesta GPS tardía no interrumpe a quien ya está moviendo el mapa.
      if (initial && _hasMapGesture) return;
      _bloc.clearSelection();
      _mapController.move(location, 15);
      updateViewport(_mapController.camera);
      _reload();
    } catch (error) {
      if (!mounted) return;
      if (error is DeviceLocationDisabledException) {
        if (!initial || !_hasInteractedWithMap) {
          _showLocationDisabledWarning();
        }
      } else {
        final message = error is DeviceLocationException
            ? error.message
            : 'No se pudo obtener la ubicación actual. Inténtalo de nuevo.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
      if (initial && !_hasMapGesture) {
        updateViewport(_mapController.camera);
        _reload();
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _onMapInteraction() {
    _hasInteractedWithMap = true;
    _hideLocationWarning();
  }

  void _hideLocationWarning() {
    if (!_showLocationWarning) return;
    _locationWarningTimer?.cancel();
    setState(() => _showLocationWarning = false);
  }

  void _showLocationDisabledWarning() {
    _locationWarningTimer?.cancel();
    setState(() {
      _currentLocation = null;
      _showLocationWarning = true;
    });
    _locationWarningTimer = Timer(
      const Duration(seconds: 2),
      _hideLocationWarning,
    );
  }

  Future<void> _openLocationSettings() async {
    _hideLocationWarning();
    try {
      if (await _locationSource.openLocationSettings()) return;
    } catch (_) {
      // Algunos dispositivos no admiten el acceso directo a Ajustes.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Abre Ajustes y activa la ubicación del dispositivo.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Widget _locationWarning() {
    return Semantics(
      liveRegion: true,
      child: Card(
        color: Colors.white,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              const Expanded(
                child: Text('La ubicación del dispositivo está desactivada.'),
              ),
              TextButton(
                onPressed: _openLocationSettings,
                child: const Text('Ajustes'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDirections(MapPlace place) async {
    // Google Maps se ocupa de calcular la ruta; WayGo solo envía el destino.
    try {
      final opened = await launchUrl(
        googleMapsDirectionsUri(place),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _showRouteError();
    } catch (_) {
      if (mounted) _showRouteError();
    }
  }

  void _showRouteError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo abrir Google Maps.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              onPointerDown: (_) {
                _onMapInteraction();
              },
              onPointerSignal: (_) {
                _onMapInteraction();
              },
              child: _mapContent(),
            ),
            if (_showLocationWarning)
              Positioned(
                left: 12,
                right: 12,
                bottom: 24,
                child: _locationWarning(),
              ),
          ],
        ),
      ),
      bottomNavigationBar: WayGoBottomNavigationBar(
        selectedIndex: 0,
        onDestinationSelected: _navigateFromMap,
      ),
    );
  }

  Widget _mapContent() {
    return Column(
      children: [
        _header(),
        _searchAndFilters(),
        _quickFilters(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              children: [
                Positioned.fill(child: _map()),
                if (_bloc.mapState == MapLoadState.empty &&
                    _currentLocation != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 30,
                    child: Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          mapEmptyMessage(
                            'No hay estaciones ni puntos de carga en esta zona.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else if (_bloc.mapState != MapLoadState.ready &&
                    _bloc.places.isEmpty)
                  Positioned.fill(child: Center(child: _mapFeedback())),
                if (_bloc.mapState == MapLoadState.error &&
                    _bloc.places.isNotEmpty)
                  Positioned(
                    top: 44,
                    left: 12,
                    right: 64,
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: TextButton.icon(
                        onPressed: _refreshMap,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text(
                          'No se pudo actualizar. Reintentar',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: _mapLabel(
                    _bloc.mapState == MapLoadState.ready
                        ? _demoData
                              ? '${_bloc.places.length} puntos · Datos de demostración'
                              : '${_bloc.places.length} puntos'
                        : _demoData
                        ? 'Datos de demostración'
                        : 'Ubicaciones',
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: 'Actualizar mapa',
                    onPressed: _refreshMap,
                    icon: const Icon(Icons.refresh, color: _darkGreen),
                  ),
                ),
                Positioned(
                  top: 60,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: 'Mi ubicación',
                    onPressed: _isLocating ? null : _locate,
                    icon: _isLocating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location, color: _darkGreen),
                  ),
                ),
                Positioned(
                  bottom: 2,
                  right: 4,
                  child: Container(
                    key: const ValueKey('map-attribution'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    color: Colors.white.withValues(alpha: 0.85),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 9, color: _darkGreen),
                    ),
                  ),
                ),
                if (_bloc.selectedPlace != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 26,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.65,
                      ),
                      child: SingleChildScrollView(child: _selectedPanel()),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _navigateFromMap(int index) async {
    _onMapInteraction();
    if (index == 2) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FavoritesScreen(
            baseUrl: _effectiveBaseUrl,
            accessToken: widget.accessToken,
            isGuest: widget.isGuest,
            onDestinationSelected: (destination) {
              Navigator.pop(context);
              _navigateFromMap(destination);
            },
          ),
        ),
      );
      return;
    }
    if (index == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => VehiclesScreen(
            baseUrl: _effectiveBaseUrl,
            accessToken: widget.accessToken,
            refreshToken: widget.refreshToken,
            isGuest: widget.isGuest,
          ),
        ),
      );
    }
    if (!mounted) return;
    if (index == 3) {
      final effectiveBaseUrl =
          widget.baseUrl ??
          Uri.parse(
            const String.fromEnvironment(
              'WAYGO_API_BASE_URL',
              defaultValue: 'http://localhost:8080',
            ),
          );
      final userInfo = UserInfoImpl(baseUrl: effectiveBaseUrl);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ConsultarPerfil(
            getUserProfile: GetUserProfile(userInfo),
            updateUserProfile: UpdateUserProfile(userInfo),
            accessToken: widget.accessToken,
            refreshToken: widget.refreshToken,
            backendBaseUrl: effectiveBaseUrl,
            isGuest: widget.isGuest,
          ),
        ),
      );
    }
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 12, 4),
    child: Row(
      children: [
        VehicleBrandLogo(
          imageUrl: _bloc.activeVehicle?.imageUrl,
          brand: _bloc.activeVehicle?.brand,
          size: 40,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mi vehículo',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              Text(
                _bloc.activeVehicle?.name ??
                    (widget.isGuest
                        ? 'Modo invitado'
                        : 'Sin vehículo seleccionado'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _darkGreen,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Notificaciones',
          icon: const Icon(Icons.notifications_none, color: _darkGreen),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => NotificationsScreen(
                loadAlerts: _loadAvailabilityAlerts,
                onViewReference: _openAlertStation,
                onDeleteAlert: _deleteAvailabilityAlert,
                onViewStation: _showDetails,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _searchAndFilters() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
    child: Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE0E6DF)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.search, color: _brightGreen),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Buscar estaciones o direcciones',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.black45, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: 'Filtros del mapa',
          onPressed: _bloc.supportsFilters ? openFilters : null,
          icon: const Icon(Icons.tune),
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: _bloc.hasAdvancedFilters
                ? _brightGreen.withValues(alpha: 0.15)
                : Colors.white,
            foregroundColor: _darkGreen,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFE0E6DF)),
            ),
          ),
        ),
      ],
    ),
  );

  void openFilters() {
    _onMapInteraction();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        return MapFiltersSheet(bloc: _bloc);
      },
    );
  }

  Widget _quickFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Row(
      children: [
        kindFilterChip('Cargadores', Icons.electric_bolt, PlaceKind.charger),
        kindFilterChip('Bicicletas', Icons.pedal_bike, PlaceKind.bikeStation),
        quickFilterChip(
          'Disponibles',
          Icons.check_circle_outline,
          selected: _bloc.availableOnly,
          onTap: _bloc.toggleAvailable,
        ),
        quickFilterChip(
          'DC Rápido',
          Icons.bolt,
          selected: _bloc.fastDcOnly,
          onTap: _bloc.canUseFastDc ? _bloc.toggleFastDc : null,
        ),
      ],
    ),
  );

  Widget kindFilterChip(String label, IconData icon, PlaceKind kind) {
    return quickFilterChip(
      label,
      icon,
      selected: _bloc.isKindSelected(kind),
      onTap: _bloc.useActiveVehicle && kind == PlaceKind.bikeStation
          ? null
          : () {
              _bloc.toggleKind(kind);
            },
    );
  }

  Widget quickFilterChip(
    String label,
    IconData icon, {
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: FilterChip(
        avatar: Icon(icon, size: 16, color: _darkGreen),
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: selected,
        onSelected: _bloc.supportsFilters && onTap != null
            ? (value) {
                _onMapInteraction();
                onTap();
              }
            : null,
        backgroundColor: Colors.white,
        selectedColor: _brightGreen.withValues(alpha: 0.15),
        showCheckmark: false,
        side: const BorderSide(color: Color(0xFFE0E6DF)),
      ),
    );
  }

  String mapEmptyMessage(String unfilteredMessage) {
    if (_bloc.filters.isActive) {
      return 'No hay resultados con estos filtros.';
    }
    return unfilteredMessage;
  }

  Widget _mapFeedback() {
    final loading = _bloc.mapState == MapLoadState.loading;
    final failed = _bloc.mapState == MapLoadState.error;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.all(24),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading) const CircularProgressIndicator(),
            if (!loading)
              Icon(
                failed ? Icons.cloud_off_outlined : Icons.location_off_outlined,
                color: _darkGreen,
              ),
            const SizedBox(height: 12),
            Text(
              loading
                  ? 'Cargando puntos del mapa…'
                  : failed
                  ? 'No se pudieron cargar las ubicaciones.'
                  : mapEmptyMessage('No hay ubicaciones disponibles.'),
              textAlign: TextAlign.center,
            ),
            if (failed) ...[
              const SizedBox(height: 10),
              TextButton(onPressed: _reload, child: const Text('Reintentar')),
            ],
          ],
        ),
      ),
    );
  }

  Widget _selectedPanel() {
    final place = _bloc.selectedDetails;
    if (_bloc.detailsState == PlaceDetailsState.ready && place != null) {
      return MapPlaceCard(
        place: place,
        demoData: _demoData,
        onClose: _bloc.clearSelection,
        onDirections: () => _openDirections(place),
        onDetails: () => _showDetails(place),
      );
    }

    final loading = _bloc.detailsState == PlaceDetailsState.loading;
    final missing = _bloc.detailsState == PlaceDetailsState.notFound;
    return Card(
      key: const ValueKey('place-feedback'),
      color: _darkGreen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _bloc.selectedPlace?.name ?? 'Punto seleccionado',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar información',
                  onPressed: _bloc.clearSelection,
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
            if (loading) const CircularProgressIndicator(),
            if (!loading)
              Text(
                missing
                    ? 'Este punto ya no está disponible.'
                    : 'No se pudo cargar la información del punto.',
                style: const TextStyle(color: Colors.white),
              ),
            if (!loading)
              TextButton(
                onPressed: _bloc.retryDetails,
                child: const Text('Reintentar'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _map() => FlutterMap(
    mapController: _mapController,
    options: MapOptions(
      initialCenter: const LatLng(41.3947, 2.1770),
      initialZoom: 13,
      minZoom: 11,
      maxZoom: maxMapZoom,
      onTap: (_, _) => _bloc.clearSelection(),
      onPositionChanged: _onPositionChanged,
      onMapReady: () => _locate(initial: true),
    ),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.example.waygo',
      ),
      MapPlaceMarker(
        places: _bloc.places,
        selectedPlace: _bloc.selectedPlace,
        currentLocation: _currentLocation,
        onPlaceTap: _bloc.selectPlace,
        onClusterTap: openCluster,
      ),
    ],
  );

  void openCluster(LatLngBounds bounds) {
    _onMapInteraction();
    final camera = _mapController.camera;
    if (camera.zoom >= maxMapZoom) return;

    _hasMapGesture = true;
    if (camera.zoom < MapPlaceMarker.clusterDetailZoom) {
      _mapController.move(bounds.center, MapPlaceMarker.clusterDetailZoom);
    } else {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(56),
          minZoom: camera.clampZoom(camera.zoom + 1),
          maxZoom: maxMapZoom,
        ),
      );
    }
    updateViewport(_mapController.camera);
    _reload();
  }

  Widget _mapLabel(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: const TextStyle(fontSize: 10, color: _darkGreen)),
  );

  Future<void> _showDetails(MapPlace place) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => PlaceDetailsScreen(
        place: place,
        demoData: _demoData,
        loadAvailabilityAlertActive:
            widget.isGuest ||
                _demoData ||
                (widget.accessToken?.isNotEmpty != true &&
                    widget.availabilityAlertsLoader == null)
            ? null
            : () async {
                if (widget.availabilityAlertsLoader == null) {
                  final api = ApiAvailabilityAlerts(
                    baseUrl: _effectiveBaseUrl,
                    accessToken: widget.accessToken ?? '',
                    isGuest: widget.isGuest,
                  );
                  try {
                    return await api.isActiveFor(place);
                  } finally {
                    api.dispose();
                  }
                }
                final alerts = await _loadAvailabilityAlerts();
                return alerts.any(
                  (alert) => alert.reference?.matchesPlace(place) ??
                      (alert.station?.id == place.id && alert.station?.kind == place.kind),
                );
              },
        deactivateAvailabilityAlert: () => _deleteStationAlert(place),
        createAvailabilityAlert: () async {
          if (_demoData) {
            throw const AvailabilityAlertException(
              'Los datos de demostración no permiten crear avisos reales.',
            );
          }
          final api = ApiAvailabilityAlerts(
            baseUrl: _effectiveBaseUrl,
            accessToken: widget.accessToken ?? '',
            isGuest: widget.isGuest,
          );
          try {
            return await api.create(place);
          } finally {
            api.dispose();
          }
        },
        isGuest: widget.isGuest,
        baseUrl: _effectiveBaseUrl,
        accessToken: widget.accessToken,
        onDirections: () => _openDirections(place),
        onDestinationSelected: (index) {
          final mapRoute = ModalRoute.of(context);
          Navigator.popUntil(context, (route) => route == mapRoute);
          _navigateFromMap(index);
        },
      ),
    ),
  );
}
