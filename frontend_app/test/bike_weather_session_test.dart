import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/bike_weather.dart';
import 'package:waygo/domain/models/bike_suitability.dart';
import 'package:waygo/ui/controllers/bike_weather_session.dart';

class _Weather implements BikeWeather {
  final positions = <LatLng>[];

  @override
  Future<BikeSuitability> getSuitability(LatLng position) async {
    positions.add(position);
    return BikeSuitability(
      level: BikeSuitabilityLevel.goodConditions,
      description: 'Good conditions',
      reasons: const [],
    );
  }
}

void main() {
  const baseUrl = 'https://api.example.test';
  const position = LatLng(41.38, 2.17);

  test('reutiliza el controlador y consulta una vez por sesión', () async {
    final source = _Weather();
    final session = BikeWeatherSession(
      weatherFactory: (_, _) => source,
    );
    final first = session.controllerFor(
      baseUrl: Uri.parse(baseUrl),
      accessToken: 'session-token',
    );
    final second = session.controllerFor(
      baseUrl: Uri.parse(baseUrl),
      accessToken: 'session-token',
    );

    expect(identical(first, second), isTrue);
    await session.loadAtStartup(position);
    await session.loadAtStartup(position);

    expect(source.positions, [position]);
    expect(first.showBanner, isTrue);
  });

  test('presenta el aviso inicial una vez y guarda su aceptación', () {
    final session = BikeWeatherSession(
      weatherFactory: (_, _) => _Weather(),
    );

    expect(session.weatherAlertAcknowledged, isFalse);
    expect(session.claimInitialAlert(), isTrue);
    expect(session.claimInitialAlert(), isFalse);
    session.acknowledgeInitialAlert();
    expect(session.weatherAlertAcknowledged, isTrue);
    expect(session.claimInitialAlert(), isFalse);
  });

  test('reinicia la sesión meteorológica al cambiar de token', () {
    final session = BikeWeatherSession(
      weatherFactory: (_, _) => _Weather(),
    );
    final first = session.controllerFor(
      baseUrl: Uri.parse(baseUrl),
      accessToken: 'first-token',
    );
    final second = session.controllerFor(
      baseUrl: Uri.parse(baseUrl),
      accessToken: 'second-token',
    );

    expect(identical(first, second), isFalse);
    expect(session.claimInitialAlert(), isTrue);
    expect(session.weatherAlertAcknowledged, isFalse);
  });
}
