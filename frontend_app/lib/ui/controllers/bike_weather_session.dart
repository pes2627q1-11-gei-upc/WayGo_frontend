import 'package:latlong2/latlong.dart';

import '../../data/repositories/api_bike_weather_impl.dart';
import '../../data/repositories/session_store.dart';
import '../../data/repositories/user_info_impl.dart';
import '../../domain/adapters/bike_weather.dart';
import 'app_language.dart';
import 'bike_weather_bloc.dart';

/// Keeps the weather request and its result for the current app session.
class BikeWeatherSession {
  BikeWeatherSession({this.weatherFactory, this.syncLanguage});

  static final BikeWeatherSession instance = BikeWeatherSession();

  final BikeWeather Function(Uri, String?)? weatherFactory;
  final Future<void> Function(Uri baseUrl, String accessToken, String language)?
  syncLanguage;

  ApiBikeWeatherImpl? _api;
  BikeWeatherBloc? _bloc;
  Uri? _baseUrl;
  String? _accessToken;
  bool _isGuest = false;
  bool _requestStarted = false;
  bool _alertPresented = false;
  bool _alertAcknowledged = false;
  String? _syncedLanguage;
  bool _needsReload = false;

  BikeWeatherBloc controllerFor({
    required Uri baseUrl,
    required String? accessToken,
    bool isGuest = false,
  }) {
    if (_bloc == null ||
        _baseUrl != baseUrl ||
        _accessToken != accessToken ||
        _isGuest != isGuest) {
      _reset();
      _baseUrl = baseUrl;
      _accessToken = accessToken;
      _isGuest = isGuest;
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

  Future<void> loadAtStartup(LatLng position) async {
    final bloc = _bloc;
    if (bloc == null || _requestStarted) return;
    _requestStarted = true;
    _needsReload = false;
    await _ensureLanguageSynced();
    if (_bloc != bloc) return;
    await bloc.load(position);
  }

  Future<void> _ensureLanguageSynced() async {
    final baseUrl = _baseUrl;
    final token = _accessToken;
    if (_isGuest ||
        baseUrl == null ||
        token == null ||
        token.trim().isEmpty ||
        SessionStore.instance.isBlocked) {
      return;
    }
    if (weatherFactory != null && syncLanguage == null) return;

    final languageCode = AppLanguage.instance.value.languageCode;
    if (_syncedLanguage == languageCode) return;

    try {
      final sync = syncLanguage ?? _defaultSyncLanguage;
      await sync(baseUrl, token, languageCode);
      if (_accessToken == token) {
        _syncedLanguage = languageCode;
      }
    } catch (_) {
      // Never block weather loading if syncing the profile language fails.
    }
  }

  static Future<void> _defaultSyncLanguage(
    Uri baseUrl,
    String accessToken,
    String language,
  ) => UserInfoImpl(
    baseUrl: baseUrl,
  ).updateProfile(accessToken, null, null, language: language);

  void skipStartupRequest() {
    _requestStarted = true;
  }

  bool get needsReload => _needsReload;

  void markLanguageSynced(String languageCode) {
    _syncedLanguage = languageCode;
  }

  void invalidateWeather() {
    _requestStarted = false;
    _needsReload = _bloc != null;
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
    _syncedLanguage = null;
    _needsReload = false;
  }
}
