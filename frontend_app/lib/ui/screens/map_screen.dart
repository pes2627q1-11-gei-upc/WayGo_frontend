import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../data/repositories/api_map_places_impl.dart';
import '../../data/repositories/api_map_place_search_impl.dart';
import '../../data/repositories/api_availability_alerts.dart';
import '../../data/repositories/session_store.dart';
import '../../data/repositories/demo_map_places_impl.dart';
import '../../data/repositories/geolocator_device_location_impl.dart';
import '../../data/repositories/user_info_impl.dart';
import '../../domain/adapters/bike_weather.dart';
import '../../domain/adapters/device_location.dart';
import '../../domain/adapters/map_place_search.dart';
import '../../domain/adapters/map_places.dart';
import '../../domain/adapters/vehicles.dart';
import '../navigation/map_route_observer.dart';
import '../navigation/place_link.dart';
import '../../domain/models/map_place.dart';
import '../../domain/models/availability_alert.dart';
import '../../domain/models/bike_suitability.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/search_map_places.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/map_bloc.dart';
import '../controllers/map_search_bloc.dart';
import '../controllers/bike_weather_bloc.dart';
import '../controllers/bike_weather_session.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/common/vehicle_brand_logo.dart';
import '../widgets/map_filters_sheet.dart';
import '../widgets/bike_weather_banner.dart';
import '../widgets/map_place_marker.dart';
import '../widgets/map_search_results.dart';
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
    this.placeSearch,
    this.deviceLocation,
    this.vehiclesSource,
    this.availabilityAlertsLoader,
    this.bikeWeather,
    this.weatherSession,
    this.isGuest = false,
  });

  final String? accessToken;
  final String? refreshToken;
  final Uri? baseUrl;
  final MapPlaces? mapPlaces;
  final MapPlaceSearch? placeSearch;
  final DeviceLocation? deviceLocation;
  final Vehicles? vehiclesSource;
  final AvailabilityAlertsLoader? availabilityAlertsLoader;
  final BikeWeather? bikeWeather;
  final BikeWeatherSession? weatherSession;
  final bool isGuest;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with RouteAware {
  static const maxMapZoom = 18.0;
  static const _viewportRefreshDelay = Duration(milliseconds: 280);

  late final MapBloc _bloc;
  late final MapPlaces _source;
  late final MapSearchBloc _searchBloc;
  late final BikeWeatherBloc _weatherBloc;
  BikeWeatherSession? _weatherSession;
  bool _weatherBannerVisible = false;
  bool _weatherAlertScheduled = false;
  bool _weatherAlertPresented = false;
  bool _weatherAlertAcknowledged = false;
  bool _weatherHintVisible = false;
  Offset? _weatherHintPosition;
  double _weatherHintWidth = 0;
  Timer? _weatherHintTimer;
  final GlobalKey _weatherOverlayStackKey = GlobalKey();
  final GlobalKey _weatherIndicatorKey = GlobalKey();
  final Object _weatherHintTapRegionGroup = Object();
  ApiMapPlaceSearchImpl? _searchApi;
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();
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
        error = context.l10n.linkedPlaceUnavailable;
      }
    } catch (_) {
      error = context.l10n.linkedPlaceLoadError;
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
      return (await api.list())
          .map(
            (alert) => AvailabilityAlert.pending(
              alert,
              status: alert.delivered
                  ? AvailabilityAlertStatus.available
                  : AvailabilityAlertStatus.waiting,
            ),
          )
          .toList();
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
      if (station == null) throw StateError(context.l10n.stationUnavailable);
      await _showDetails(station);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.openStationError)));
      }
    } finally {
      api.dispose();
      _openingAlertStation = false;
      if (mounted) _openPendingAlert();
    }
  }

  Future<void> _openAlertDirections(PendingAvailabilityAlert alert) async {
    if (_openingAlertStation) return;
    _openingAlertStation = true;
    final session = SessionStore.instance.session;
    final api = ApiMapPlacesImpl(baseUrl: _effectiveBaseUrl);
    try {
      final place = await api.getById(
        alert.pointId,
        alert.kind == 'bike' ? PlaceKind.bikeStation : PlaceKind.charger,
      );
      if (!mounted || SessionStore.instance.session != session) return;
      if (place == null) throw StateError(context.l10n.stationUnavailable);
      await _openDirections(place);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.googleMapsOpenRetry)),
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
    final searchSource =
        widget.placeSearch ??
        (_searchApi = ApiMapPlaceSearchImpl(baseUrl: _effectiveBaseUrl));
    _searchBloc = MapSearchBloc(SearchMapPlaces(searchSource));
    final injectedWeather = widget.bikeWeather;
    if (injectedWeather == null) {
      _weatherSession = widget.weatherSession ?? BikeWeatherSession.instance;
      _weatherBloc = _weatherSession!.controllerFor(
        baseUrl: _effectiveBaseUrl,
        accessToken: widget.accessToken,
        isGuest: widget.isGuest,
      );
      _weatherBannerVisible = _weatherSession!.weatherAlertAcknowledged;
    } else {
      _weatherBloc = BikeWeatherBloc(injectedWeather);
    }
    _weatherBloc.addListener(_refresh);
    _bloc.addListener(_refresh);
    _loadActiveVehicle();
    AvailabilityAlertEvents.instance.addListener(_openPendingAlert);
    placeLinks.attach(_receivePlaceLink);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPendingAlert();
      _maybeShowWeatherAlert();
    });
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
    if (!widget.isGuest &&
        widget.baseUrl != null &&
        SessionStore.instance.isBlocked) {
      unawaited(SessionStore.instance.refreshBlockedStatus(_effectiveBaseUrl));
    }
    final session = _weatherSession;
    if (session != null && session.needsReload && _currentLocation != null) {
      unawaited(session.loadAtStartup(_currentLocation!));
    }
    _maybeShowWeatherAlert();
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
    if (!mounted) return;
    final session = _weatherSession;
    _weatherBannerVisible = _weatherBloc.showBanner &&
        (session?.weatherAlertAcknowledged ?? _weatherAlertAcknowledged);
    setState(() {});
    _maybeShowWeatherAlert();
  }

  void _maybeShowWeatherAlert() {
    if (!mounted ||
        !_weatherBloc.showBanner ||
        _weatherBannerVisible ||
        _weatherAlertScheduled) {
      return;
    }
    _weatherAlertScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _weatherAlertScheduled = false;
      if (!mounted ||
          !_weatherBloc.showBanner ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      final session = _weatherSession;
      if (session != null) {
        if (session.weatherAlertAcknowledged ||
            !session.claimInitialAlert()) {
          if (mounted && session.weatherAlertAcknowledged) {
            setState(() => _weatherBannerVisible = true);
          }
          return;
        }
      } else {
        if (_weatherAlertPresented || _weatherAlertAcknowledged) return;
        _weatherAlertPresented = true;
      }

      final suitability = _weatherBloc.suitability;
      if (suitability == null) return;
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => PopScope(
            canPop: false,
            child: AlertDialog(
              key: const ValueKey('bike-weather-alert'),
              title: Text(context.l10n.bikeWeatherAlertTitle),
              content: _weatherAlertContent(suitability),
              actions: [
                TextButton(
                  key: const ValueKey('bike-weather-alert-accept'),
                  onPressed: () {
                    session?.acknowledgeInitialAlert();
                    if (session == null) _weatherAlertAcknowledged = true;
                    Navigator.of(dialogContext).pop();
                    if (mounted) setState(() => _weatherBannerVisible = true);
                  },
                  child: Text(context.l10n.bikeWeatherAlertAccept),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _weatherIndicator() {
    final suitability = _weatherBloc.suitability;
    if (!_weatherBannerVisible ||
        !_weatherBloc.showBanner ||
        suitability == null) {
      return const SizedBox.shrink();
    }

    final (label, color) = switch (suitability.level) {
      BikeSuitabilityLevel.notRecommended => (
        context.l10n.bikeWeatherNotRecommended,
        const Color(0xFFC62828),
      ),
      BikeSuitabilityLevel.withCaution => (
        context.l10n.bikeWeatherWithCaution,
        const Color(0xFF9A6700),
      ),
      BikeSuitabilityLevel.goodConditions => (
        context.l10n.bikeWeatherGoodConditions,
        const Color(0xFF2E7D32),
      ),
    };

    return TapRegion(
      groupId: _weatherHintTapRegionGroup,
      onTapOutside: (_) => _hideWeatherHint(),
      child: KeyedSubtree(
        key: _weatherIndicatorKey,
        child: IconButton(
          key: const ValueKey('bike-weather-indicator'),
          tooltip: label,
          onPressed: _toggleWeatherHint,
          icon: Icon(Icons.pedal_bike_rounded, color: color),
        ),
      ),
    );
  }

  void _toggleWeatherHint() {
    if (_weatherHintVisible) {
      _hideWeatherHint();
      return;
    }
    final target =
        _weatherIndicatorKey.currentContext?.findRenderObject();
    final overlay =
        _weatherOverlayStackKey.currentContext?.findRenderObject();
    if (target is! RenderBox || overlay is! RenderBox) return;

    final targetOffset = target.localToGlobal(
      Offset.zero,
      ancestor: overlay,
    );
    final width = (targetOffset.dx - 20).clamp(0.0, 320.0).toDouble();
    _weatherHintTimer?.cancel();
    setState(() {
      _weatherHintWidth = width;
      _weatherHintPosition = Offset(
        targetOffset.dx - width - 8,
        targetOffset.dy,
      );
      _weatherHintVisible = true;
    });
    _weatherHintTimer = Timer(
      const Duration(seconds: 5),
      _hideWeatherHint,
    );
  }

  void _hideWeatherHint() {
    _weatherHintTimer?.cancel();
    _weatherHintTimer = null;
    if (!_weatherHintVisible || !mounted) return;
    setState(() {
      _weatherHintVisible = false;
      _weatherHintPosition = null;
    });
  }

  Widget _weatherAlertContent(BikeSuitability suitability) {
    final l10n = context.l10n;
    final (summary, color, icon) = switch (suitability.level) {
      BikeSuitabilityLevel.notRecommended => (
        l10n.bikeWeatherSummaryNotRecommended,
        const Color(0xFFC62828),
        Icons.warning_amber_rounded,
      ),
      BikeSuitabilityLevel.withCaution => (
        l10n.bikeWeatherSummaryWithCaution,
        const Color(0xFF9A6700),
        Icons.info_outline_rounded,
      ),
      BikeSuitabilityLevel.goodConditions => (
        l10n.bikeWeatherSummaryGoodConditions,
        const Color(0xFF2E7D32),
        Icons.pedal_bike_rounded,
      ),
    };
    final reasons = suitability.reasons
        .map((reason) => reason.trim())
        .where((reason) => reason.isNotEmpty)
        .toSet()
        .toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                summary,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          l10n.bikeWeatherReasons,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: Scrollbar(
            thumbVisibility: reasons.length > 3,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: reasons.isEmpty
                    ? [Text('• ${l10n.bikeWeatherNoReasons}')]
                    : [
                        for (final reason in reasons)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('• '),
                                Expanded(child: Text(reason)),
                              ],
                            ),
                          ),
                      ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    placeLinks.detach(_receivePlaceLink);
    AvailabilityAlertEvents.instance.removeListener(_openPendingAlert);
    mapRouteObserver.unsubscribe(this);
    _viewportTimer?.cancel();
    _locationWarningTimer?.cancel();
    _weatherHintTimer?.cancel();
    _searchBloc.dispose();
    _weatherBloc.removeListener(_refresh);
    if (_weatherSession == null) _weatherBloc.dispose();
    _searchApi?.dispose();
    _searchText.dispose();
    _searchFocus.dispose();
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
      if (initial) {
        final session = _weatherSession;
        if (session != null) {
          unawaited(session.loadAtStartup(location));
        } else if (_weatherBloc.state == BikeWeatherState.hidden) {
          unawaited(_weatherBloc.load(location));
        }
      }
      // Una respuesta GPS tardía no interrumpe a quien ya está moviendo el mapa.
      if (initial && _hasMapGesture) return;
      _bloc.clearSelection();
      _mapController.move(location, 15);
      updateViewport(_mapController.camera);
      _reload();
    } catch (error) {
      if (initial) _weatherSession?.skipStartupRequest();
      if (!mounted) return;
      if (error is DeviceLocationDisabledException) {
        if (!initial || !_hasInteractedWithMap) {
          _showLocationDisabledWarning();
        }
      } else {
        final message = error is DeviceLocationException
            ? context.localizedMessage(error.message)!
            : context.l10n.locationError;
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
      SnackBar(
        content: Text(context.l10n.enableDeviceLocationHint),
        duration: const Duration(seconds: 2),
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
              Expanded(
                child: Text(context.l10n.deviceLocationDisabled),
              ),
              TextButton(
                onPressed: _openLocationSettings,
                child: Text(context.l10n.openLocationSettings),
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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.googleMapsOpenError)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: SafeArea(
        child: Stack(
          key: _weatherOverlayStackKey,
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
            if (_weatherHintVisible &&
                _weatherHintPosition != null &&
                _weatherBloc.showBanner &&
                _weatherBloc.suitability != null)
              Positioned(
                left: _weatherHintPosition!.dx,
                top: _weatherHintPosition!.dy,
                child: TapRegion(
                  groupId: _weatherHintTapRegionGroup,
                  child: SizedBox(
                    width: _weatherHintWidth,
                    child: BikeWeatherBanner(
                      suitability: _weatherBloc.suitability!,
                    ),
                  ),
                ),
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
                          mapEmptyMessage(context.l10n.noPlacesInArea),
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
                        label: Text(
                          context.l10n.mapRefreshError,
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
                              ? context.l10n.demoPointCount(_bloc.places.length)
                              : context.l10n.pointCount(_bloc.places.length)
                        : _demoData
                        ? context.l10n.demoData
                        : context.l10n.locations,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: context.l10n.refreshMap,
                    onPressed: _refreshMap,
                    icon: const Icon(Icons.refresh, color: _darkGreen),
                  ),
                ),
                Positioned(
                  top: 60,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: context.l10n.myLocation,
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
                Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight,
                    ),
                    child: MapSearchResults(
                      bloc: _searchBloc,
                      focusNode: _searchFocus,
                      onSelected: _openSearchResult,
                    ),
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
                context.l10n.myVehicle,
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              Text(
                _bloc.activeVehicle?.name ??
                    (widget.isGuest
                        ? context.l10n.guestMode
                        : context.l10n.noVehicleSelected),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _darkGreen,
                ),
              ),
            ],
          ),
        ),
        _weatherIndicator(),
        IconButton(
          tooltip: context.l10n.notifications,
          icon: const Icon(Icons.notifications_none, color: _darkGreen),
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => NotificationsScreen(
                loadAlerts: _loadAvailabilityAlerts,
                onViewReference: _openAlertStation,
                onDirectionsReference: _openAlertDirections,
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
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchText,
            builder: (context, value, _) => TextField(
              key: const ValueKey('map-search-field'),
              controller: _searchText,
              focusNode: _searchFocus,
              onChanged: _searchBloc.updateQuery,
              onTapOutside: (_) => _searchFocus.unfocus(),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: context.l10n.searchPlaces,
                prefixIcon: const Icon(Icons.search, color: _brightGreen),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.l10n.clearPlaceSearch,
                        icon: const Icon(Icons.close),
                        onPressed: _clearSearch,
                      ),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE0E6DF)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: context.l10n.mapFilters,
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

  void _clearSearch() {
    _searchText.clear();
    _searchBloc.updateQuery('');
  }

  void _openSearchResult(MapPlace place) {
    _searchFocus.unfocus();
    _clearSearch();
    _onMapInteraction();
    _hasMapGesture = true;
    _mapController.move(place.position, maxMapZoom);
    updateViewport(_mapController.camera);
    _reload();
    unawaited(_bloc.selectPlace(place));
  }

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
        kindFilterChip(
          context.l10n.chargers,
          Icons.electric_bolt,
          PlaceKind.charger,
        ),
        kindFilterChip(
          context.l10n.bikes,
          Icons.pedal_bike,
          PlaceKind.bikeStation,
        ),
        quickFilterChip(
          context.l10n.availablePlural,
          Icons.check_circle_outline,
          selected: _bloc.availableOnly,
          onTap: _bloc.toggleAvailable,
        ),
        quickFilterChip(
          context.l10n.fastDc,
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
      return context.l10n.noFilterResults;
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
                  ? context.l10n.loadingMapPlaces
                  : failed
                  ? context.l10n.mapPlacesLoadError
                  : mapEmptyMessage(context.l10n.noLocations),
              textAlign: TextAlign.center,
            ),
            if (failed) ...[
              const SizedBox(height: 10),
              TextButton(onPressed: _reload, child: Text(context.l10n.retry)),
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
                    _bloc.selectedPlace?.name ?? context.l10n.selectedPlace,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.closeInformation,
                  onPressed: _bloc.clearSelection,
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
            if (loading) const CircularProgressIndicator(),
            if (!loading)
              Text(
                missing
                    ? context.l10n.placeUnavailable
                    : context.l10n.placeLoadError,
                style: const TextStyle(color: Colors.white),
              ),
            if (!loading)
              TextButton(
                onPressed: _bloc.retryDetails,
                child: Text(context.l10n.retry),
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
            throw AvailabilityAlertException(
              context.l10n.demoAlertsUnavailable,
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
