import 'package:latlong2/latlong.dart';

import '../../data/repositories/api_bike_weather_impl.dart';
import '../../domain/adapters/bike_weather.dart';
import 'bike_weather_bloc.dart';

/// Keeps the weather request and its result for the current app session.
class BikeWeatherSession {
  BikeWeatherSession({this.weatherFactory});

  static final BikeWeatherSession instance = BikeWeatherSession();

  final BikeWeather Function(Uri, String?)? weatherFactory;

  ApiBikeWeatherImpl? _api;
  BikeWeatherBloc? _bloc;
  Uri? _baseUrl;
  String? _accessToken;
  bool _requestStarted = false;
  bool _alertPresented = false;
  bool _alertAcknowledged = false;

  BikeWeatherBloc controllerFor({
    required Uri baseUrl,
    required String? accessToken,
  }) {
    if (_bloc == null ||
        _baseUrl != baseUrl ||
        _accessToken != accessToken) {
      _reset();
      _baseUrl = baseUrl;
      _accessToken = accessToken;
      final factory = weatherFactory;
      final source = factory == null
          ? (_api = ApiBikeWeatherImpl(
              baseUrl: baseUrl,
              accessToken: accessToken,
            ))
          : factory(baseUrl, accessToken);
      _bloc = BikeWeatherBloc(source);
    }
    return _bloc!;
  }

  Future<void> loadAtStartup(LatLng position) {
    final bloc = _bloc;
    if (bloc == null || _requestStarted) return Future.value();
    _requestStarted = true;
    return bloc.load(position);
  }

  void skipStartupRequest() {
    _requestStarted = true;
  }

  bool get weatherAlertAcknowledged => _alertAcknowledged;

  bool claimInitialAlert() {
    if (_alertPresented || _alertAcknowledged) return false;
    _alertPresented = true;
    return true;
  }

  void acknowledgeInitialAlert() {
    _alertAcknowledged = true;
  }

  void _reset() {
    _bloc?.dispose();
    _api?.dispose();
    _bloc = null;
    _api = null;
    _requestStarted = false;
    _alertPresented = false;
    _alertAcknowledged = false;
  }
}
