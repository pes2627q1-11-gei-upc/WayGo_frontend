import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/bike_weather.dart';
import 'package:waygo/domain/adapters/device_location.dart';
import 'package:waygo/domain/models/bike_suitability.dart';
import 'package:waygo/ui/controllers/bike_weather_bloc.dart';

class WeatherStub implements BikeWeather {
  WeatherStub(this.response);
  final Future<BikeSuitability> Function(LatLng) response;
  final positions = <LatLng>[];

  @override
  Future<BikeSuitability> getSuitability(LatLng position) {
    positions.add(position);
    return response(position);
  }
}

class LocationStub implements DeviceLocation {
  LocationStub(this.response);
  final Future<LatLng> Function() response;
  int calls = 0;

  @override
  Future<LatLng> currentPosition() {
    calls++;
    return response();
  }

  @override
  Future<bool> openLocationSettings() async => false;
}

void main() {
  final barcelona = LatLng(41.387437, 2.168650);
  final girona = LatLng(41.9794, 2.8214);
  final result = BikeSuitability(
    level: BikeSuitabilityLevel.withCaution,
    description: 'Precaució',
    reasons: ['Vent'],
  );

  test('empieza oculto y no consulta ningún servicio', () {
    final source = WeatherStub((_) async => result);
    final bloc = BikeWeatherBloc(source);
    addTearDown(bloc.dispose);
    expect(bloc.state, BikeWeatherState.hidden);
    expect(bloc.suitability, isNull);
    expect(bloc.showBanner, isFalse);
    expect(source.positions, isEmpty);
  });

  test(
    'reutiliza la posición del mapa sin solicitar GPS y notifica el resultado',
    () async {
      final source = WeatherStub((_) async => result);
      final location = LocationStub(
        () async => throw StateError('unexpected GPS'),
      );
      final bloc = BikeWeatherBloc(source, deviceLocation: location);
      addTearDown(bloc.dispose);
      final states = <BikeWeatherState>[];
      bloc.addListener(() => states.add(bloc.state));
      await bloc.load(barcelona);
      expect(states, [BikeWeatherState.loading, BikeWeatherState.ready]);
      expect(bloc.suitability, same(result));
      expect(bloc.showBanner, isTrue);
      expect(source.positions, [barcelona]);
      expect(location.calls, 0);
    },
  );

  test(
    'obtiene la ubicación mediante el adaptador existente cuando se solicita',
    () async {
      final source = WeatherStub((_) async => result);
      final location = LocationStub(() async => barcelona);
      final bloc = BikeWeatherBloc(source, deviceLocation: location);
      addTearDown(bloc.dispose);
      await bloc.loadCurrentLocation();
      expect(location.calls, 1);
      expect(source.positions, [barcelona]);
      expect(bloc.state, BikeWeatherState.ready);
    },
  );

  test('sin ubicación no consulta el clima ni muestra un aviso', () async {
    final source = WeatherStub((_) async => result);
    final bloc = BikeWeatherBloc(source);
    addTearDown(bloc.dispose);
    await bloc.load(null);
    await bloc.loadCurrentLocation();
    expect(bloc.state, BikeWeatherState.hidden);
    expect(bloc.showBanner, isFalse);
    expect(source.positions, isEmpty);
  });

  for (final error in [
    const DeviceLocationDisabledException(),
    const DeviceLocationException('permission denied'),
    TimeoutException('GPS unavailable'),
  ]) {
    test('oculta el aviso si falla el GPS: ${error.runtimeType}', () async {
      final source = WeatherStub((_) async => result);
      final location = LocationStub(() => throw error);
      final bloc = BikeWeatherBloc(source, deviceLocation: location);
      addTearDown(bloc.dispose);
      final states = <BikeWeatherState>[];
      bloc.addListener(() => states.add(bloc.state));
      await bloc.loadCurrentLocation();
      expect(states, [BikeWeatherState.loading, BikeWeatherState.hidden]);
      expect(bloc.showBanner, isFalse);
      expect(source.positions, isEmpty);
    });
  }

  test(
    'elimina el resultado anterior si el servicio falla y permite reintentar',
    () async {
      var fails = false;
      final source = WeatherStub((_) {
        if (fails) throw StateError('503');
        return Future.value(result);
      });
      final bloc = BikeWeatherBloc(source);
      addTearDown(bloc.dispose);
      await bloc.load(barcelona);
      fails = true;
      await bloc.load(barcelona);
      expect(bloc.state, BikeWeatherState.unavailable);
      expect(bloc.suitability, isNull);
      expect(bloc.showBanner, isFalse);
      fails = false;
      await bloc.load(barcelona);
      expect(bloc.state, BikeWeatherState.ready);
      expect(source.positions, hasLength(3));
    },
  );

  test('comparte peticiones simultáneas para las mismas coordenadas', () async {
    final response = Completer<BikeSuitability>();
    final source = WeatherStub((_) => response.future);
    final bloc = BikeWeatherBloc(source);
    addTearDown(bloc.dispose);
    final first = bloc.load(barcelona);
    final second = bloc.load(LatLng(barcelona.latitude, barcelona.longitude));
    expect(second, same(first));
    expect(source.positions, hasLength(1));
    response.complete(result);
    await Future.wait([first, second]);
    expect(bloc.state, BikeWeatherState.ready);
  });

  test('no duplica una consulta GPS pendiente', () async {
    final position = Completer<LatLng>();
    final source = WeatherStub((_) async => result);
    final location = LocationStub(() => position.future);
    final bloc = BikeWeatherBloc(source, deviceLocation: location);
    addTearDown(bloc.dispose);
    final first = bloc.loadCurrentLocation();
    final second = bloc.loadCurrentLocation();
    expect(second, same(first));
    expect(location.calls, 1);
    position.complete(barcelona);
    await first;
    expect(source.positions, [barcelona]);
  });

  for (final oldFails in [false, true]) {
    test(
      'ignora una respuesta antigua (error: $oldFails) al cambiar ubicación',
      () async {
        final old = Completer<BikeSuitability>();
        final source = WeatherStub(
          (position) =>
              position == barcelona ? old.future : Future.value(result),
        );
        final bloc = BikeWeatherBloc(source);
        addTearDown(bloc.dispose);
        final first = bloc.load(barcelona);
        await bloc.load(girona);
        if (oldFails) {
          old.completeError(StateError('old failure'));
        } else {
          old.complete(
            BikeSuitability(
              level: BikeSuitabilityLevel.notRecommended,
              description: 'Antiguo',
              reasons: [],
            ),
          );
        }
        await first;
        expect(bloc.state, BikeWeatherState.ready);
        expect(bloc.suitability, same(result));
      },
    );
  }

  test(
    'perder la ubicación invalida una consulta meteorológica pendiente',
    () async {
      final response = Completer<BikeSuitability>();
      final bloc = BikeWeatherBloc(WeatherStub((_) => response.future));
      addTearDown(bloc.dispose);
      final pending = bloc.load(barcelona);
      await bloc.load(null);
      response.complete(result);
      await pending;
      expect(bloc.state, BikeWeatherState.hidden);
      expect(bloc.suitability, isNull);
    },
  );

  test(
    'ignora un GPS antiguo si el mapa aporta una posición más reciente',
    () async {
      final position = Completer<LatLng>();
      final source = WeatherStub((_) async => result);
      final bloc = BikeWeatherBloc(
        source,
        deviceLocation: LocationStub(() => position.future),
      );
      addTearDown(bloc.dispose);
      final locating = bloc.loadCurrentLocation();
      await bloc.load(girona);
      position.complete(barcelona);
      await locating;
      expect(source.positions, [girona]);
      expect(bloc.suitability, same(result));
    },
  );

  test('no notifica ni inicia consultas después de dispose', () async {
    final response = Completer<BikeSuitability>();
    final source = WeatherStub((_) => response.future);
    final location = LocationStub(() async => barcelona);
    final bloc = BikeWeatherBloc(source, deviceLocation: location);
    var notifications = 0;
    bloc.addListener(() => notifications++);
    final pending = bloc.load(barcelona);
    expect(notifications, 1);
    bloc.dispose();
    response.complete(result);
    await pending;
    await bloc.load(barcelona);
    await bloc.loadCurrentLocation();
    expect(notifications, 1);
    expect(source.positions, hasLength(1));
    expect(location.calls, 0);
  });
}
