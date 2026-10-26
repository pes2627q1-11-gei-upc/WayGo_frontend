import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/device_location.dart';
import 'package:waygo/domain/adapters/map_places.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/screens/map_screen.dart';

class _Response implements MapPlaces {
  _Response(this.result);

  final Future<List<MapPlace>> Function() result;

  @override
  Future<List<MapPlace>> getPlaces(MapViewport viewport) => result();

  @override
  Future<MapPlace?> getPlace(MapPlace place) async => null;
}

class _Location implements DeviceLocation {
  _Location(this.result);

  final Future<LatLng> Function() result;

  @override
  Future<LatLng> currentPosition() => result();
}

void main() {
  testWidgets('muestra error de mapa y recupera al reintentar', (tester) async {
    var attempts = 0;
    final source = _Response(() async {
      attempts++;
      if (attempts == 1) throw Exception('Sin conexión');
      return [];
    });

    await tester.pumpWidget(MaterialApp(home: MapScreen(mapPlaces: source)));
    await tester.pumpAndSettle();
    expect(find.text('No se pudieron cargar las ubicaciones.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('No hay ubicaciones disponibles.'), findsOneWidget);
    expect(find.byKey(const ValueKey('place-card')), findsNothing);
  });
  testWidgets('muestra la ubicación al solicitarla', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: _Response(() async => []),
          deviceLocation: _Location(() async => const LatLng(41.3947, 2.1770)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Mi ubicación'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('current-location-marker')),
      findsOneWidget,
    );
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
