import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/data/repositories/api_availability_alerts.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/models/availability_alert.dart';
import 'package:waygo/ui/screens/availability_notifications_screen.dart';

const station = MapPlace(id: 'ambici_7', name: 'AMBici 7',
  position: LatLng(41.4, 2.1), kind: PlaceKind.bikeStation,
  bikeSystem: 'AMBici', availableBikes: 0, available: true);

void main() {
  test('push valida datos y conserva la apertura hasta que exista el mapa', () {
    final events = AvailabilityAlertEvents();
    expect(events.receive({'alert_id': '1', 'point_id': '', 'kind': 'bike'}, open: true), isFalse);
    expect(events.takePending(), isNull);
    expect(events.receive({'alert_id': '42', 'point_id': 'ambici_7', 'kind': 'bike'}, open: true), isTrue);
    expect(events.takePending()?.pointId, 'ambici_7');
    expect(events.takePending(), isNull);
    events.receive({'alert_id': '42', 'point_id': 'ambici_7', 'kind': 'bike'}, open: true);
    events.clear();
    expect(events.takePending(), isNull);
    events.dispose();
  });

  testWidgets('push recarga el listado abierto y retira el aviso enviado', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      onViewStation: (_) {},
      loadAlerts: () async => ++calls == 1
        ? [const AvailabilityAlert(station: station)] : [],
    )));
    await tester.pumpAndSettle();
    expect(find.text(station.name), findsOneWidget);
    AvailabilityAlertEvents.instance.receive({
      'alert_id': '42', 'point_id': station.id, 'kind': 'bike',
    });
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Todavía no tienes avisos activos'), findsOneWidget);
  });

  testWidgets('push vuelve a consultar el aviso de la ficha abierta', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
      place: station, onDirections: () {}, onDestinationSelected: (_) {},
      loadAvailabilityAlertActive: () async => ++calls == 1,
    )));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Aviso activo'), 200);
    AvailabilityAlertEvents.instance.receive({
      'alert_id': '42', 'point_id': station.id, 'kind': 'bike',
    });
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Aviso activo'), findsNothing);
    expect(find.text('Avisar disponibilidad'), findsOneWidget);
  });

  test('GET autenticado devuelve avisos pendientes sin pedir FID', () async {
    final api = ApiAvailabilityAlerts(baseUrl: Uri.parse('http://localhost'),
      accessToken: 'access', sessions: SessionStore(),
      installationId: () async => throw StateError('No se debe pedir FID'),
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/stations/availability-alerts/');
        expect(request.headers['Authorization'], 'Bearer access');
        return http.Response(jsonEncode([
          {'id': 1, 'point_id': station.id, 'point_name': station.name,
            'kind': 'bike', 'active': true, 'notified_at': null},
          {'id': 2, 'point_id': 'old', 'point_name': 'Antiguo',
            'kind': 'bike', 'active': false},
        ]), 200);
      }));
    final alerts = await api.list();
    expect(alerts.length, 1);
    expect(alerts.single.pointId, station.id);
  });

  testWidgets('lista real sin coordenadas abre referencia correcta', (tester) async {
    final api = ApiAvailabilityAlerts(baseUrl: Uri.parse('http://localhost'),
      accessToken: 'access', sessions: SessionStore(),
      client: MockClient((_) async => http.Response(jsonEncode([
        {'id': 1, 'point_id': station.id, 'point_name': station.name,
          'kind': 'bike', 'active': true},
      ]), 200)));
    String? opened;
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      loadAlerts: () async => (await api.list()).map(AvailabilityAlert.pending).toList(),
      onViewStation: (_) {},
      onViewReference: (alert) async { opened = alert.pointId; },
    )));
    await tester.pumpAndSettle();
    expect(find.text(station.name), findsOneWidget);
    expect(find.textContaining('Esperando bicicletas'), findsOneWidget);
    await tester.tap(find.text('Ver detalles ›'));
    expect(opened, station.id);
  });

  for (final active in [true, false]) {
    testWidgets('ficha consulta aviso activo=$active al abrir', (tester) async {
      final result = Completer<bool>();
      await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
        place: station, onDirections: () {}, onDestinationSelected: (_) {},
        loadAvailabilityAlertActive: () => result.future,
      )));
      await tester.scrollUntilVisible(find.text('Consultando aviso…'), 200);
      expect(tester.widget<OutlinedButton>(find.widgetWithText(
        OutlinedButton, 'Consultando aviso…')).onPressed, isNull);
      result.complete(active);
      await tester.pumpAndSettle();
      expect(find.text(active ? 'Aviso activo' : 'Avisar disponibilidad'), findsOneWidget);
    });
  }

  testWidgets('error al consultar estado permite reintentar', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
      place: station, onDirections: () {}, onDestinationSelected: (_) {},
      loadAvailabilityAlertActive: () async {
        if (++calls == 1) throw Exception('sin conexión');
        return true;
      },
    )));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Reintentar consulta del aviso'), 200);
    await tester.tap(find.text('Reintentar consulta del aviso'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Aviso activo'), findsOneWidget);
  });
}
