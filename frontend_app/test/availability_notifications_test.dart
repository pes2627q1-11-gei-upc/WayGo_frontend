import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_map_places_impl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/models/availability_alert.dart';
import 'package:waygo/ui/screens/availability_notifications_screen.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';

MapPlace station(String system, int? count) => MapPlace(id: system,
  name: 'Estación $system', address: 'Barcelona',
  position: const LatLng(41.4, 2.1), kind: PlaceKind.bikeStation,
  bikeSystem: system, availableBikes: count);

void main() {
  for (final system in ['Bicing', 'AMBici']) {
    for (final counts in <List<int?>>[[0, 0], [1, 0], [0, null], [null, 0], [-1, 0]]) {
      test('API recuento $system $counts', () async {
        final api = ApiMapPlacesImpl(
          baseUrl: Uri.parse('http://localhost:8080'),
          client: MockClient((_) async => http.Response(jsonEncode({
            'type': 'Feature',
            'geometry': {'type': 'Point', 'coordinates': [2.1, 41.4]},
            'properties': {
              'point_id': system, 'system': system,
              'available_electric_bikes': counts[0],
              'available_mechanical_bikes': counts[1],
            },
          }), 200)));
        final result = await api.getPlace(station(system, null));
        expect(result!.availableBikes, counts.contains(null) || counts.contains(-1)
            ? null : counts[0]! + counts[1]!);
      });
    }
  }

  for (final system in ['Bicing', 'AMBici']) {
    for (final count in <int?>[0, 3, null]) {
      testWidgets('$system disponibilidad $count', (tester) async {
        final place = station(system, count);
        await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
          place: place, onDirections: () {}, onDestinationSelected: (_) {})));
        await tester.scrollUntilVisible(find.text('Cómo llegar'), 200);
        expect(
          find.text('Avisar disponibilidad'),
          count == 0 ? findsOneWidget : findsNothing,
        );
      });
    }
  }
  for (final status in <String?>['OPEN', 'CLOSE', 'UNKNOWN', null]) {
    testWidgets('punto de carga con estado $status', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const point = MapPlace(
        id: 'charging_1',
        name: 'Punto de carga',
        position: LatLng(41.4, 2.1),
        kind: PlaceKind.charger,
      );
      final api = ApiMapPlacesImpl(
        baseUrl: Uri.parse('http://localhost:8080'),
        client: MockClient((_) async => http.Response(jsonEncode({
          'type': 'Feature',
          'geometry': {'type': 'Point', 'coordinates': [2.1, 41.4]},
          'properties': {'point_id': point.id, 'status': status},
        }), 200)),
      );
      final place = await api.getPlace(point);
      var calls = 0;
      await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
        place: place!,
        onDirections: () {},
        onDestinationSelected: (_) {},
        createAvailabilityAlert: () async {
          calls++;
          return true;
        },
      )));
      await tester.scrollUntilVisible(find.text('Cómo llegar'), 200);
      final button = find.text('Avisar disponibilidad');
      if (status == 'OPEN' || status == 'CLOSE') {
        await tester.scrollUntilVisible(button, 200);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(calls, 1);
      } else {
        expect(button, findsNothing);
      }
    });
  }

  testWidgets('carga, error, reintento, lista y selección', (tester) async {
    final pending = Completer<List<AvailabilityAlert>>();
    var calls = 0;
    MapPlace? selected;
    final place = station('AMBici', 0);
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      loadAlerts: () {
        calls++;
        return calls == 1 ? pending.future : Future.value([AvailabilityAlert(station: place)]);
      }, onViewStation: (value) { selected = value; })));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.completeError(Exception('sin conexión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.textContaining('Esperando bicicletas'), findsOneWidget);
    await tester.tap(find.text('Ver detalles ›'));
    expect(selected, same(place));
  });
  testWidgets('vacío y pendiente son distintos', (tester) async {
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      loadAlerts: () async => [], onViewStation: (_) {})));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no tienes avisos activos'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      key: const ValueKey('pending'), onViewStation: (_) {})));
    await tester.pumpAndSettle();
    expect(find.textContaining('estará disponible próximamente'), findsOneWidget);
  });
  testWidgets('botón cómo llegar e información de aviso recibido', (tester) async {
    PendingAvailabilityAlert? directionsAlert;
    final alertDelivered = const AvailabilityAlert.pending(
      PendingAvailabilityAlert(id: 10, pointId: 'st_1', pointName: 'Estación Recibida', kind: 'bike', delivered: true),
      status: AvailabilityAlertStatus.available,
    );
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      loadAlerts: () async => [alertDelivered],
      onViewStation: (_) {},
      onDirectionsReference: (ref) async { directionsAlert = ref; },
    )));
    await tester.pumpAndSettle();
    expect(find.text('Estación Recibida'), findsOneWidget);
    expect(find.text('Recibido'), findsOneWidget);
    await tester.tap(find.text('Cómo llegar'));
    await tester.pumpAndSettle();
    expect(directionsAlert?.id, 10);
  });
}
