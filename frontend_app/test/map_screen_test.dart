import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/bike_weather.dart';
import 'package:waygo/domain/adapters/device_location.dart';
import 'package:waygo/domain/adapters/map_place_search.dart';
import 'package:waygo/domain/adapters/map_places.dart';
import 'package:waygo/domain/adapters/vehicles.dart';
import 'package:waygo/domain/models/vehicle.dart';
import 'package:waygo/domain/models/bike_suitability.dart';
import 'package:waygo/l10n/app_localizations.dart';
import 'package:waygo/ui/navigation/map_route_observer.dart';
import 'package:waygo/ui/screens/consultar_perfil.dart';
import 'package:waygo/domain/models/map_filters.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/screens/map_screen.dart';
import 'package:waygo/ui/controllers/bike_weather_session.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/ui/screens/vehicles_screen.dart';
import 'package:waygo/ui/screens/availability_notifications_screen.dart';
import 'package:waygo/ui/widgets/map_filters_sheet.dart';

class _Response implements FilteredMapPlaces {
  _Response(this.result, {this.onQuery});

  final Future<List<MapPlace>> Function() result;
  final ValueChanged<MapFilters>? onQuery;

  @override
  Future<List<MapConnector>> getChargerTypes() async {
    return const [MapConnector('IEC_62196_T2', 'Tipo 2')];
  }

  @override
  Future<List<MapPlace>> getPlaces(
    MapViewport viewport, {
    MapFilters filters = const MapFilters(),
  }) {
    onQuery?.call(filters);
    return result();
  }

  @override
  Future<MapPlace?> getPlace(MapPlace place) async => null;
}

class _DetailsResponse extends _Response {
  _DetailsResponse(super.result);
  @override
  Future<MapPlace?> getPlace(MapPlace place) async => place;
}

class _SearchResponse implements MapPlaceSearch {
  final requests = <String, Completer<List<MapPlace>>>{};

  @override
  Future<List<MapPlace>> search(String query) {
    final response = Completer<List<MapPlace>>();
    requests[query] = response;
    return response.future;
  }
}

class _Location implements DeviceLocation {
  _Location(this.result, {this.canOpenSettings = true});

  final Future<LatLng> Function() result;
  final bool canOpenSettings;
  int settingsOpenCount = 0;

  @override
  Future<LatLng> currentPosition() => result();

  @override
  Future<bool> openLocationSettings() async {
    settingsOpenCount++;
    return canOpenSettings;
  }
}

class _Weather implements BikeWeather {
  _Weather(this.response);

  final Future<BikeSuitability> Function(LatLng) response;
  final positions = <LatLng>[];

  @override
  Future<BikeSuitability> getSuitability(LatLng position) {
    positions.add(position);
    return response(position);
  }
}

class _ActiveVehicles implements Vehicles {
  List<Vehicle> rows = [];
  int requests = 0;

  @override
  Future<List<Vehicle>> list() async {
    requests++;
    return rows;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('consulta el tiempo con la ubicación GPS del mapa', (tester) async {
    const position = LatLng(41.387437, 2.168650);
    final weather = _Weather(
      (_) async => BikeSuitability(
        level: BikeSuitabilityLevel.goodConditions,
        description:
            'La idoneïtat per anar en bicicleta és bona segons les condicions actuals.',
        reasons: const [],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(() async => position),
          bikeWeather: weather,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(weather.positions, [position]);
    expect(find.byKey(const ValueKey('bike-weather-alert')), findsOneWidget);
    expect(find.text('Condiciones estables.'), findsNothing);
    expect(
      find.text('Las condiciones actuales son favorables para ir en bicicleta.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('La idoneïtat per anar en bicicleta'),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('bike-weather-banner')), findsNothing);
    expect(find.byType(FlutterMap), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bike-weather-alert-accept')));
    await tester.pumpAndSettle();
    final indicator = find.byKey(const ValueKey('bike-weather-indicator'));
    final hint = find.byKey(const ValueKey('bike-weather-banner'));
    expect(indicator, findsOneWidget);
    expect(hint, findsNothing);

    await tester.tap(indicator);
    await tester.pump();
    expect(hint, findsOneWidget);
    final indicatorRect = tester.getRect(indicator);
    final hintRect = tester.getRect(hint);
    expect(hintRect.top, greaterThanOrEqualTo(indicatorRect.bottom));
    expect(hintRect.left, greaterThanOrEqualTo(0));
    expect(
      hintRect.right,
      lessThanOrEqualTo(tester.getSize(find.byType(Scaffold)).width),
    );
    await tester.pump(const Duration(seconds: 4));
    expect(hint, findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(hint, findsNothing);

    await tester.tap(indicator);
    await tester.pump();
    expect(hint, findsOneWidget);
    await tester.tap(find.byType(FlutterMap));
    await tester.pump(const Duration(milliseconds: 300));
    expect(hint, findsNothing);
  });

  for (final (locale, title, summary, accept) in [
    (
      'es',
      'Aviso meteorológico',
      'Puedes ir en bicicleta, pero toma precauciones.',
      'Aceptar',
    ),
    (
      'ca',
      'Avís meteorològic',
      'Pots anar amb bicicleta, però pren precaucions.',
      "D'acord",
    ),
    (
      'en',
      'Weather alert',
      'You can cycle, but take precautions.',
      'Got it',
    ),
  ]) {
    testWidgets('traduce el aviso meteorológico al idioma $locale', (
      tester,
    ) async {
      final weather = _Weather(
        (_) async => BikeSuitability(
          level: BikeSuitabilityLevel.withCaution,
          description: 'La idoneïtat és moderada.',
          reasons: const [],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MapScreen(
            isGuest: true,
            mapPlaces: _Response(() async => []),
            deviceLocation: _Location(
              () async => const LatLng(41.387, 2.168),
            ),
            bikeWeather: weather,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(title), findsOneWidget);
      expect(find.text(summary), findsOneWidget);
      expect(find.text(accept), findsOneWidget);
      expect(find.text('La idoneïtat és moderada.'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('bike-weather-alert-accept')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bike-weather-indicator')), findsOneWidget);
      expect(find.byKey(const ValueKey('bike-weather-banner')), findsNothing);
    });
  }

  testWidgets('muestra el aviso una vez y reutiliza la consulta al volver al mapa', (tester) async {
    const position = LatLng(41.387437, 2.168650);
    final weather = _Weather(
      (_) async => BikeSuitability(
        level: BikeSuitabilityLevel.goodConditions,
        description: 'Condiciones estables.',
        reasons: const [],
      ),
    );
    final session = BikeWeatherSession(
      weatherFactory: (_, _) => weather,
    );
    Widget map(Key key) => MaterialApp(
      home: MapScreen(
        key: key,
        isGuest: true,
        accessToken: 'test-token',
        mapPlaces: _Response(() async => []),
        deviceLocation: _Location(() async => position),
        weatherSession: session,
      ),
    );

    await tester.pumpWidget(map(const ValueKey('first-map')));
    await tester.pumpAndSettle();
    expect(weather.positions, [position]);
    expect(find.byKey(const ValueKey('bike-weather-alert')), findsOneWidget);
    expect(find.byKey(const ValueKey('bike-weather-banner')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bike-weather-alert-accept')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bike-weather-indicator')), findsOneWidget);

    await tester.pumpWidget(map(const ValueKey('second-map')));
    await tester.pumpAndSettle();
    expect(weather.positions, [position]);
    expect(find.byKey(const ValueKey('bike-weather-alert')), findsNothing);
    expect(find.byKey(const ValueKey('bike-weather-indicator')), findsOneWidget);
    expect(find.byKey(const ValueKey('bike-weather-banner')), findsNothing);
  });

  testWidgets('mantiene el mapa si falla el servicio meteorológico', (tester) async {
    final weather = _Weather((_) async => throw StateError('offline'));
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(() async => const LatLng(41.387, 2.168)),
          bikeWeather: weather,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(weather.positions, hasLength(1));
    expect(find.byKey(const ValueKey('bike-weather-banner')), findsNothing);
    expect(find.byType(FlutterMap), findsOneWidget);
  });

  testWidgets('omite el tiempo si la ubicación no está disponible', (tester) async {
    final weather = _Weather(
      (_) async => BikeSuitability(
        level: BikeSuitabilityLevel.goodConditions,
        description: 'Condiciones estables.',
        reasons: const [],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(
            () async => throw const DeviceLocationDisabledException(),
          ),
          bikeWeather: weather,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(weather.positions, isEmpty);
    expect(find.byKey(const ValueKey('bike-weather-banner')), findsNothing);
    expect(find.byType(FlutterMap), findsOneWidget);
  });

  testWidgets('busca desde tres caracteres e ignora respuestas anteriores', (
    tester,
  ) async {
    const place = MapPlace(
      id: 'search-bike',
      name: 'Estación de Sants',
      position: LatLng(41.378, 2.141),
      kind: PlaceKind.bikeStation,
      bikeSystem: 'Bicing',
    );
    final search = _SearchResponse();
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _DetailsResponse(() async => []),
          placeSearch: search,
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('map-search-field'));

    await tester.enterText(input, 'sa ');
    await tester.pump(const Duration(milliseconds: 350));
    expect(search.requests, isEmpty);

    await tester.enterText(input, ' san ');
    await tester.pump(const Duration(milliseconds: 299));
    expect(search.requests, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(search.requests.keys, ['san']);

    await tester.enterText(input, 'sants');
    await tester.pump(const Duration(milliseconds: 300));
    search.requests['sants']!.complete([place]);
    await tester.pumpAndSettle();
    search.requests['san']!.complete([]);
    await tester.pumpAndSettle();

    final result = find.widgetWithText(ListTile, place.name);
    expect(result, findsOneWidget);
    await tester.tap(result);
    await tester.pumpAndSettle();

    expect(result, findsNothing);
    expect(find.text(place.name), findsOneWidget);
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(map.mapController!.camera.center, place.position);
  });

  testWidgets('agrupa más puntos con un contador por tipo y permite acercarse', (
    tester,
  ) async {
    var requests = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _Response(() async {
            requests++;
            return const [
              MapPlace(
                id: 'nearby-bike',
                name: 'Estación cercana',
                position: LatLng(41.3947, 2.1760),
                kind: PlaceKind.bikeStation,
              ),
              MapPlace(
                id: 'second-bike',
                name: 'Segunda estación cercana',
                position: LatLng(41.3947, 2.1780),
                kind: PlaceKind.bikeStation,
              ),
              MapPlace(
                id: 'nearby-charger',
                name: 'Cargador cercano',
                position: LatLng(41.3947, 2.1770),
                kind: PlaceKind.charger,
              ),
            ];
          }),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final group = find.byTooltip('2 estaciones de bicicletas · 1 cargador');
    final bike = find.byKey(const ValueKey('marker-nearby-bike'));
    final secondBike = find.byKey(const ValueKey('marker-second-bike'));
    final charger = find.byKey(const ValueKey('marker-nearby-charger'));
    expect(group, findsOneWidget);
    expect(
      find.descendant(of: group, matching: find.byIcon(Icons.pedal_bike)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: group, matching: find.byIcon(Icons.electric_bolt)),
      findsOneWidget,
    );
    expect(bike, findsNothing);
    expect(secondBike, findsNothing);
    expect(charger, findsNothing);

    await tester.tap(group);
    await tester.pumpAndSettle();

    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(map.mapController!.camera.zoom, greaterThan(15));
    expect(group, findsNothing);
    expect(bike, findsOneWidget);
    expect(secondBike, findsOneWidget);
    expect(charger, findsOneWidget);
    expect(requests, 2);
  });

  testWidgets('consulta de nuevo al filtrar y dibuja la respuesta más reciente', (
    tester,
  ) async {
    const charger = MapPlace(
      id: 'charger',
      name: 'Cargador de prueba',
      position: LatLng(41.3917, 2.1770),
      kind: PlaceKind.charger,
    );
    const bike = MapPlace(
      id: 'bike',
      name: 'Estación de prueba',
      position: LatLng(41.3980, 2.1770),
      kind: PlaceKind.bikeStation,
    );
    final filters = <MapFilters>[];
    final oldResponse = Completer<List<MapPlace>>();
    final newResponse = Completer<List<MapPlace>>();
    final responses = [
      Future.value([charger, bike]),
      oldResponse.future,
      newResponse.future,
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _Response(
            () => responses[filters.length - 1],
            onQuery: filters.add,
          ),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chargerMarker = find.byKey(const ValueKey('marker-charger'));
    final bikeMarker = find.byKey(const ValueKey('marker-bike'));
    expect(chargerMarker, findsOneWidget);
    expect(bikeMarker, findsOneWidget);
    expect(filters.single.isActive, isFalse);

    final chargers = find.widgetWithText(FilterChip, 'Cargadores');
    await tester.tap(chargers);
    await tester.pump();
    expect(filters.last.kinds, {PlaceKind.charger});
    expect(bikeMarker, findsNothing);

    await tester.tap(chargers);
    await tester.pump();
    expect(filters.last.isActive, isFalse);
    expect(filters[1].kinds, {PlaceKind.charger});

    newResponse.complete([bike]);
    await tester.pumpAndSettle();
    oldResponse.complete([charger]);
    await tester.pumpAndSettle();
    expect(chargerMarker, findsNothing);
    expect(bikeMarker, findsOneWidget);
    expect(filters, hasLength(3));
  });

  testWidgets('el vehículo activo deshabilita filtros incompatibles', (
    tester,
  ) async {
    final filters = <MapFilters>[];
    final vehicles = _ActiveVehicles()
      ..rows = const [
        Vehicle(
          licensePlate: '1234 ABC',
          brand: 'Marca',
          model: 'Modelo',
          active: true,
          specs: VehicleSpecs(maxAcPowerKw: 22),
        ),
      ];
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async => [], onQuery: filters.add),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
          vehiclesSource: vehicles,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Filtros del mapa'));
    await tester.pumpAndSettle();
    final current = find.widgetWithText(FilterChip, 'DC');
    await tester.tap(current);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(current).selected, isTrue);
    expect(filters, hasLength(1));

    await tester.tap(find.widgetWithText(FilterChip, 'Usar vehículo activo'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(current).selected, isFalse);
    expect(tester.widget<FilterChip>(current).onSelected, isNull);
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Tipo 2')).onSelected,
      isNull,
    );
    expect(find.widgetWithText(FilterChip, 'Bicing'), findsNothing);

    final minPower = find.byWidgetPredicate((widget) {
      return widget is TextField &&
          widget.decoration?.labelText == 'Potencia mínima (kW)';
    });
    await tester.ensureVisible(minPower);
    await tester.enterText(minPower, '22,5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final tabs = find.byType(SegmentedButton<MapFilterSection>);
    await tester.tap(find.descendant(of: tabs, matching: find.text('Bicicletas')));
    await tester.pumpAndSettle();
    expect(find.text('Tipo de corriente'), findsNothing);
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Bicing')).onSelected,
      isNull,
    );
    expect(filters, hasLength(1));
    await tester.tap(find.text('Aplicar filtros'));
    await tester.pumpAndSettle();
    expect(filters, hasLength(2));
    expect(filters.last.charging.currents, isEmpty);
    expect(filters.last.charging.minPower, 22.5);
    expect(filters.last.vehicle?.maxAcPowerKw, 22);
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'DC Rápido')).onSelected,
      isNull,
    );
  });

  testWidgets('recarga los avisos al volver de la ficha', (tester) async {
    const station = MapPlace(id: 'bicing_1', name: 'Bicing 1',
      position: LatLng(41.4, 2.1), kind: PlaceKind.bikeStation);
    var hasAlert = true;
    await tester.pumpWidget(MaterialApp(home: MapScreen(
      vehiclesSource: _ActiveVehicles(),
      mapPlaces: _Response(() async => []),
      availabilityAlertsLoader: () async =>
        hasAlert ? [const AvailabilityAlert(station: station)] : [],
      deviceLocation: _Location(() async => const LatLng(41.4, 2.1)),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver estación ›'));
    await tester.pumpAndSettle();
    hasAlert = false; // Simula la retirada del aviso mientras se consulta la ficha.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Notificaciones'), findsOneWidget);
    expect(find.text('Todavía no tienes avisos activos'), findsOneWidget);
  });

  testWidgets('campana, volver al mapa y ficha del aviso correcta', (tester) async {
    const station = MapPlace(id: 'ambici-42', name: 'AMBici 42',
      position: LatLng(41.4, 2.1), kind: PlaceKind.bikeStation);
    await tester.pumpWidget(MaterialApp(home: MapScreen(
      vehiclesSource: _ActiveVehicles(),
      mapPlaces: _Response(() async => []),
      availabilityAlertsLoader: () async => [const AvailabilityAlert(station: station)],
      deviceLocation: _Location(() async => const LatLng(41.4, 2.1)),
    )));
    await tester.pumpAndSettle();
    final map = tester.state(find.byType(MapScreen));
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    expect(find.text('Avisos de disponibilidad'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(MapScreen)), same(map));
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver estación ›'));
    await tester.pumpAndSettle();
    expect(tester.widget<PlaceDetailsScreen>(find.byType(PlaceDetailsScreen)).place.id, station.id);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Avisos de disponibilidad'), findsOneWidget);
    await tester.tap(find.text('Ver estación ›'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mapa'));
    await tester.pumpAndSettle();
    expect(find.text('Avisos de disponibilidad'), findsNothing);
    expect(tester.state(find.byType(MapScreen)), same(map));
  });

  for (final throughProfile in [false, true]) {
    testWidgets(
      'actualiza el vehículo al volver de ${throughProfile ? "Perfil → Vehículos" : "Vehículos"}',
      (tester) async {
        final vehicles = _ActiveVehicles();
        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: [mapRouteObserver],
            home: MapScreen(
              vehiclesSource: vehicles,
              mapPlaces: _Response(() async => []),
              deviceLocation: _Location(
                () async => const LatLng(41.3947, 2.1770),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sin vehículo seleccionado'), findsOneWidget);
        final originalMap = tester.state(find.byType(MapScreen));
        final originalCenter = tester
            .widget<FlutterMap>(find.byType(FlutterMap))
            .mapController!
            .camera
            .center;

        if (throughProfile) {
          await tester.tap(find.text('Perfil'));
          await tester.pumpAndSettle();
          expect(find.byType(ConsultarPerfil), findsOneWidget);
        }
        await tester.tap(find.text('Vehículos'));
        await tester.pumpAndSettle();
        expect(find.byType(VehiclesScreen), findsOneWidget);
        // Simula el estado confirmado por el servidor tras seleccionar un coche.
        vehicles.rows = [
          const Vehicle(
            licensePlate: '4321 BCD',
            brand: 'BMW',
            model: 'i4',
            active: true,
          ),
        ];
        await tester.tap(find.text('Mapa'));
        await tester.pumpAndSettle();
        expect(find.text('BMW i4'), findsOneWidget);
        expect(find.text('Sin vehículo seleccionado'), findsNothing);
        expect(vehicles.requests, 2);
        expect(tester.state(find.byType(MapScreen)), same(originalMap));
        expect(
          tester
              .widget<FlutterMap>(find.byType(FlutterMap))
              .mapController!
              .camera
              .center,
          originalCenter,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('navega desde detalles a vehículos y vuelve al mismo mapa', (
    tester,
  ) async {
    const point = MapPlace(
      id: 'test-point',
      name: 'Estación de prueba',
      position: LatLng(41.3957, 2.1770),
      kind: PlaceKind.bikeStation,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          isGuest: true,
          mapPlaces: _DetailsResponse(() async => [point]),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('marker-test-point')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver detalles'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailsScreen), findsOneWidget);
    await tester.tap(find.text('Vehículos'));
    await tester.pumpAndSettle();
    expect(find.byType(VehiclesScreen), findsOneWidget);
    await tester.tap(find.text('Mapa'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailsScreen), findsNothing);
    expect(find.byKey(const ValueKey('place-card')), findsOneWidget);
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(
      map.mapController!.camera.center.latitude,
      closeTo(41.3947, 0.00001),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra error de mapa y recupera al reintentar', (tester) async {
    var attempts = 0;
    final source = _Response(() async {
      attempts++;
      if (attempts == 1) throw Exception('Sin conexión');
      return [];
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: source,
          deviceLocation: _Location(
            () async =>
                throw const DeviceLocationException('Ubicación no disponible.'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No se pudieron cargar las ubicaciones.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('No hay ubicaciones disponibles.'), findsOneWidget);
    expect(find.byKey(const ValueKey('place-card')), findsNothing);
  });
  testWidgets('centra al entrar y permite volver a la ubicación', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(
      map.mapController!.camera.center.latitude,
      closeTo(41.3947, 0.00001),
    );
    expect(map.mapController!.camera.zoom, 15);
    map.mapController!.move(const LatLng(41.42, 2.20), 14);
    await tester.pump();
    expect(map.mapController!.camera.center.latitude, closeTo(41.42, 0.00001));

    await tester.tap(find.byTooltip('Mi ubicación'));
    await tester.pumpAndSettle();
    expect(
      map.mapController!.camera.center.latitude,
      closeTo(41.3947, 0.00001),
    );

    final mapBox = tester.getRect(find.byType(FlutterMap));
    final attribution = tester.getRect(
      find.byKey(const ValueKey('map-attribution')),
    );
    expect(attribution.right, closeTo(mapBox.right - 4, 1));
    expect(attribution.bottom, closeTo(mapBox.bottom - 2, 1));
    expect(
      find.byKey(const ValueKey('current-location-marker')),
      findsOneWidget,
    );
  });

  testWidgets('agrupa movimientos y conserva los marcadores al actualizar', (
    tester,
  ) async {
    const place = MapPlace(
      id: 'refresh-test',
      name: 'Cargador de prueba',
      position: LatLng(41.3947, 2.1770),
      kind: PlaceKind.charger,
    );
    final pendingRefresh = Completer<List<MapPlace>>();
    var requests = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async {
            requests++;
            if (requests == 2) return pendingRefresh.future;
            return const [place];
          }),
          deviceLocation: _Location(() async => place.position),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 1);
    final marker = find.byKey(const ValueKey('marker-refresh-test'));
    expect(marker, findsOneWidget);

    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final controller = map.mapController!;
    void moveMap(double latitude) {
      controller.move(LatLng(latitude, 2.1770), 15);
      map.options.onPositionChanged!(controller.camera, true);
    }

    moveMap(41.3950);
    await tester.pump(const Duration(milliseconds: 200));
    moveMap(41.3952);
    await tester.pump(const Duration(milliseconds: 279));
    expect(requests, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(requests, 2);
    expect(marker, findsOneWidget);

    moveMap(41.3954);
    pendingRefresh.complete([]);
    await tester.pump();
    expect(marker, findsOneWidget);

    await tester.tap(find.byTooltip('Actualizar mapa'));
    await tester.pump(const Duration(milliseconds: 280));
    expect(requests, 3);
    expect(marker, findsOneWidget);
  });

  testWidgets('una ubicación tardía respeta el movimiento del usuario', (
    tester,
  ) async {
    final pending = Completer<LatLng>();
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(() => pending.future),
        ),
      ),
    );
    await tester.pump();
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final camera = map.mapController!.camera;
    map.options.onPositionChanged!(camera, true);
    pending.complete(const LatLng(37.42, -122.08));
    await tester.pumpAndSettle();
    expect(
      map.mapController!.camera.center.latitude,
      closeTo(camera.center.latitude, 0.00001),
    );
    // La ubicación queda fuera del área visible y no debe forzar el centrado.
    final markers = tester
        .widget<MarkerLayer>(find.byType(MarkerLayer))
        .markers;
    expect(markers.any((marker) => marker.point.latitude == 37.42), isTrue);
  });

  testWidgets('oculta el aviso al mover el mapa y solo lo repite en Mi ubicación', (
    tester,
  ) async {
    final location = _Location(
      () async => throw const DeviceLocationDisabledException(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async => []),
          deviceLocation: location,
        ),
      ),
    );
    await tester.pump();
    final warning = find.text('La ubicación del dispositivo está desactivada.');
    expect(warning, findsOneWidget);

    final mapPoint =
        tester.getTopLeft(find.byType(FlutterMap)) + const Offset(200, 40);
    await tester.dragFrom(mapPoint, const Offset(80, 0));
    await tester.pump();
    expect(warning, findsNothing);
    await tester.pumpAndSettle();
    expect(warning, findsNothing);

    await tester.tapAt(mapPoint);
    await tester.pump();
    expect(warning, findsNothing);

    await tester.tap(find.byTooltip('Mi ubicación'));
    await tester.pump();
    expect(warning, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(warning, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(warning, findsNothing);

    await tester.tap(find.byTooltip('Mi ubicación'));
    await tester.pump();
    expect(warning, findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Ajustes'));
    await tester.pumpAndSettle();
    expect(location.settingsOpenCount, 1);
    expect(warning, findsNothing);

    await tester.tapAt(mapPoint);
    await tester.pump(const Duration(milliseconds: 300));
    expect(warning, findsNothing);
  });

  for (final (language, warning, settings, hint) in [
    (
      'ca',
      'La ubicació del dispositiu està desactivada.',
      'Configuració',
      'Obre Configuració i activa la ubicació del dispositiu.',
    ),
    (
      'en',
      'Device location is turned off.',
      'Settings',
      'Open Settings and turn on device location.',
    ),
  ]) {
    testWidgets('traduce el aviso de ubicación y su alternativa en $language', (
      tester,
    ) async {
      final location = _Location(
        () async => throw const DeviceLocationDisabledException(),
        canOpenSettings: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MapScreen(
            mapPlaces: _Response(() async => []),
            deviceLocation: location,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(warning), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, settings));
      await tester.pumpAndSettle();
      expect(location.settingsOpenCount, 1);
      expect(find.text(hint), findsOneWidget);
    });
  }

  testWidgets('mantiene el mapa si se deniega la ubicación', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(
            () async => throw const DeviceLocationException(
              'No se concedió acceso a la ubicación.',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Mi ubicación'));
    await tester.pumpAndSettle();

    expect(find.text('No se concedió acceso a la ubicación.'), findsOneWidget);
    expect(find.byKey(const ValueKey('current-location-marker')), findsNothing);
  });
}
