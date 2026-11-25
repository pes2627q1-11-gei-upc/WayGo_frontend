import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/device_location.dart';
import 'package:waygo/domain/adapters/map_places.dart';
import 'package:waygo/domain/adapters/vehicles.dart';
import 'package:waygo/domain/models/vehicle.dart';
import 'package:waygo/ui/navigation/map_route_observer.dart';
import 'package:waygo/ui/screens/consultar_perfil.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/screens/map_screen.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/ui/screens/vehicles_screen.dart';
import 'package:waygo/ui/screens/availability_notifications_screen.dart';

class _Response implements MapPlaces {
  _Response(this.result);

  final Future<List<MapPlace>> Function() result;

  @override
  Future<List<MapPlace>> getPlaces(MapViewport viewport) => result();

  @override
  Future<MapPlace?> getPlace(MapPlace place) async => null;
}

class _DetailsResponse extends _Response {
  _DetailsResponse(super.result);
  @override
  Future<MapPlace?> getPlace(MapPlace place) async => place;
}

class _Location implements DeviceLocation {
  _Location(this.result);

  final Future<LatLng> Function() result;

  @override
  Future<LatLng> currentPosition() => result();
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

  testWidgets('filtra los marcadores por tipo sin volver a consultar', (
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
                id: 'charger',
                name: 'Cargador de prueba',
                position: LatLng(41.3917, 2.1770),
                kind: PlaceKind.charger,
                currentType: 'DC',
                speedCategory: 'Fast',
                available: true,
              ),
              MapPlace(
                id: 'mixed',
                name: 'Punto mixto ultrarrápido',
                position: LatLng(41.3947, 2.1735),
                kind: PlaceKind.charger,
                currentType: 'AC/DC',
                speedCategory: 'Super-fast',
                available: false,
              ),
              MapPlace(
                id: 'ac',
                name: 'Punto AC rápido',
                position: LatLng(41.3947, 2.1805),
                kind: PlaceKind.charger,
                currentType: 'AC',
                speedCategory: 'Fast',
              ),
              MapPlace(
                id: 'semi',
                name: 'Punto DC semirrápido',
                position: LatLng(41.3895, 2.1770),
                kind: PlaceKind.charger,
                currentType: 'DC',
                speedCategory: 'Semi-fast',
              ),
              MapPlace(
                id: 'bike',
                name: 'Estación de prueba',
                position: LatLng(41.3957, 2.1770),
                kind: PlaceKind.bikeStation,
                hasAvailableBikes: true,
              ),
              MapPlace(
                id: 'empty-bike',
                name: 'Estación operativa sin bicis',
                position: LatLng(41.3980, 2.1770),
                kind: PlaceKind.bikeStation,
                available: true,
              ),
            ];
          }),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chargerMarker = find.byKey(const ValueKey('marker-charger'));
    final bikeMarker = find.byKey(const ValueKey('marker-bike'));
    expect(chargerMarker, findsOneWidget);
    expect(bikeMarker, findsOneWidget);

    for (final label in ['Cargadores', 'Bicicletas']) {
      final chip = find.widgetWithText(FilterChip, label);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(chip).selected, isTrue);
      expect(chargerMarker, label == 'Cargadores' ? findsOneWidget : findsNothing);
      expect(bikeMarker, label == 'Bicicletas' ? findsOneWidget : findsNothing);

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.widget<FilterChip>(chip).selected, isFalse);
      expect(chargerMarker, findsOneWidget);
      expect(bikeMarker, findsOneWidget);
    }

    final fastChip = find.widgetWithText(FilterChip, 'DC Rápido');
    await tester.ensureVisible(fastChip);
    await tester.tap(fastChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(fastChip).selected, isTrue);
    expect(chargerMarker, findsOneWidget);
    expect(find.byKey(const ValueKey('marker-mixed')), findsOneWidget);
    expect(find.byKey(const ValueKey('marker-ac')), findsNothing);
    expect(find.byKey(const ValueKey('marker-semi')), findsNothing);
    expect(bikeMarker, findsNothing);

    await tester.tap(fastChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(fastChip).selected, isFalse);
    expect(find.byKey(const ValueKey('marker-ac')), findsOneWidget);
    expect(find.byKey(const ValueKey('marker-semi')), findsOneWidget);
    expect(bikeMarker, findsOneWidget);

    final availableChip = find.widgetWithText(FilterChip, 'Disponibles');
    final emptyBikeMarker = find.byKey(const ValueKey('marker-empty-bike'));
    await tester.ensureVisible(availableChip);
    await tester.tap(availableChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(availableChip).selected, isTrue);
    expect(chargerMarker, findsOneWidget);
    expect(bikeMarker, findsOneWidget);
    expect(emptyBikeMarker, findsNothing);
    expect(find.byKey(const ValueKey('marker-mixed')), findsNothing);

    await tester.tap(availableChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(availableChip).selected, isFalse);
    expect(emptyBikeMarker, findsOneWidget);
    expect(requests, 1);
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
    expect(find.text('Todavía no tienes avisos de disponibilidad.'), findsOneWidget);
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
