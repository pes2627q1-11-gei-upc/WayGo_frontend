import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/adapters/bike_weather.dart';
import '../../domain/models/bike_suitability.dart';
import '../../ui/controllers/app_language.dart';
import 'session_store.dart';

class ApiBikeWeatherImpl implements BikeWeather {
  ApiBikeWeatherImpl({
    required this.baseUrl,
    this.accessToken,
    http.Client? client,
    SessionStore? sessionStore,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _session = sessionStore ?? SessionStore.instance;

  final Uri baseUrl;
  final String? accessToken;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;
  final SessionStore _session;

  @override
  Future<BikeSuitability> getSuitability(LatLng position) async {
    final latitude = position.latitude;
    final longitude = position.longitude;
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw ArgumentError.value(position, 'position', 'Invalid coordinates');
    }
    if (accessToken?.isNotEmpty != true) throw SessionRejected();

    // La fecha actual, el idioma del perfil y la caché los resuelve el backend.
    // La app nunca necesita las credenciales del servicio XEMA.
    final url = baseUrl.replace(
      path: '/api/v1/weather/suitability/',
      queryParameters: {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
      },
      fragment: '',
    );
    final response = await _session
        .authorized(
          baseUrl,
          accessToken!,
          (token) => _client.get(
            url,
            headers: {
              'Accept': 'application/json',
              'Accept-Language': AppLanguage.instance.value.languageCode,
              'Authorization': 'Bearer $token',
            },
          ),
        )
        .timeout(timeout);
    if (response.statusCode != 200) {
      throw StateError('Weather unavailable (HTTP ${response.statusCode})');
    }

    final value = jsonDecode(utf8.decode(response.bodyBytes));
    if (value is! Map ||
        value['suitability'] is! int ||
        value['suitability'] < 0 ||
        value['suitability'] > 2 ||
        value['suitabilityDescription'] is! String ||
        (value['suitabilityDescription'] as String).trim().isEmpty ||
        value['reasons'] is! List ||
        (value['reasons'] as List).any((reason) => reason is! String)) {
      throw const FormatException('Invalid bike suitability');
    }
    return BikeSuitability(
      level: BikeSuitabilityLevel.values[value['suitability'] as int],
      description: value['suitabilityDescription'] as String,
      reasons: (value['reasons'] as List).cast<String>(),
    );
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
