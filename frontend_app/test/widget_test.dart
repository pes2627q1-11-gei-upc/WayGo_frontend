import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/device_location.dart';
import 'package:waygo/data/repositories/demo_map_places_impl.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/screens/map_screen.dart';

// La prueba usa una posición fija y no depende del GPS del dispositivo.
class _FixedLocation implements DeviceLocation {
  @override
  Future<LatLng> currentPosition() async => const LatLng(41.401, 2.1755);

  @override
  Future<bool> openLocationSettings() async => false;
}

void main() {
  test('Google Maps recibe el destino del punto seleccionado', () {
    final place = demoPlaces.first;
    final uri = googleMapsDirectionsUri(place);

    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/dir/');
    expect(uri.queryParameters['api'], '1');
    expect(
      uri.queryParameters['destination'],
      '${place.position.latitude},${place.position.longitude}',
    );
  });

  test('Hay cargadores y estaciones de bicicletas en los datos locales', () {
    expect(demoPlaces.any((place) => place.kind == PlaceKind.charger), isTrue);
    expect(
      demoPlaces.any((place) => place.kind == PlaceKind.bikeStation),
      isTrue,
    );
  });

  testWidgets('Al pulsar un punto aparece su información', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapScreen(
          mapPlaces: const DemoMapPlacesImpl(),
          deviceLocation: _FixedLocation(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('marker-mallorca')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('place-card')), findsOneWidget);
    expect(find.text('Cómo llegar'), findsOneWidget);
    expect(find.text('Ver detalles'), findsOneWidget);

    await tester.tap(find.text('Ver detalles'));
    await tester.pumpAndSettle();
    expect(find.text(demoPlaces.first.description!), findsOneWidget);
  });
}
