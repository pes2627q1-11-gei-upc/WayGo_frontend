import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/adapters/bike_weather.dart';
import '../../domain/adapters/device_location.dart';
import '../../domain/models/bike_suitability.dart';

enum BikeWeatherState { hidden, loading, ready, unavailable }

class BikeWeatherBloc extends ChangeNotifier {
  BikeWeatherBloc(this.source, {this.deviceLocation});

  final BikeWeather source;
  final DeviceLocation? deviceLocation;
  BikeWeatherState _state = BikeWeatherState.hidden;
  BikeSuitability? _suitability;
  int _request = 0;
  bool _disposed = false;
  bool _locating = false;
  LatLng? _pendingPosition;
  Future<void>? _pending;

  BikeWeatherState get state => _state;
  BikeSuitability? get suitability => _suitability;
  bool get showBanner => _state == BikeWeatherState.ready;

  // El mapa puede compartir su posición sin solicitar permisos ni GPS otra vez.
  // null indica que no hay ubicación: oculta también cualquier resultado previo.
  Future<void> load(LatLng? position) {
    if (_disposed) return Future.value();
    if (position == null) {
      _hide();
      return Future.value();
    }
    final pending = _pending;
    if (!_locating &&
        pending != null &&
        _pendingPosition?.latitude == position.latitude &&
        _pendingPosition?.longitude == position.longitude) {
      return pending;
    }
    final request = ++_request;
    _locating = false;
    _pendingPosition = position;
    _state = BikeWeatherState.loading;
    _suitability = null;
    final future = _load(position, request);
    _pending = future;
    notifyListeners();
    return future;
  }

  // Alternativa para una pantalla que no disponga ya de la posición del mapa.
  Future<void> loadCurrentLocation() {
    if (_disposed) return Future.value();
    final location = deviceLocation;
    if (location == null) return load(null);
    if (_locating && _pending != null) return _pending!;
    final request = ++_request;
    _locating = true;
    _pendingPosition = null;
    _state = BikeWeatherState.loading;
    _suitability = null;
    final future = _locate(location, request);
    _pending = future;
    notifyListeners();
    return future;
  }

  Future<void> _locate(DeviceLocation location, int request) async {
    final LatLng position;
    try {
      position = await Future.sync(location.currentPosition);
    } catch (_) {
      if (_isCurrent(request)) _hide();
      return;
    }
    if (!_isCurrent(request)) return;
    _locating = false;
    _pendingPosition = position;
    await _load(position, request);
  }

  Future<void> _load(LatLng position, int request) async {
    try {
      final result = await Future.sync(() => source.getSuitability(position));
      if (!_isCurrent(request)) return;
      _suitability = result;
      _state = BikeWeatherState.ready;
    } catch (_) {
      if (!_isCurrent(request)) return;
      _suitability = null;
      _state = BikeWeatherState.unavailable;
    }
    if (!_isCurrent(request)) return;
    _pending = null;
    _pendingPosition = null;
    notifyListeners();
  }

  bool _isCurrent(int request) => !_disposed && request == _request;

  void _hide() {
    ++_request;
    _locating = false;
    _pending = null;
    _pendingPosition = null;
    _suitability = null;
    _state = BikeWeatherState.hidden;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_request;
    super.dispose();
  }
}
