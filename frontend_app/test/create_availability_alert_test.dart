import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/data/repositories/api_availability_alerts.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/screens/availability_notifications_screen.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';

const station = MapPlace(id: 'bicing_1', name: 'Estación 1',
  position: LatLng(41.4, 2.1), kind: PlaceKind.bikeStation,
  bikeSystem: 'Bicing', availableBikes: 0, available: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  for (final outcome in ['éxito', 'error', 'pendiente']) {
    testWidgets('confirmación de desactivación $outcome', (tester) async {
      final pending = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
        place: station, onDirections: () {}, onDestinationSelected: (_) {},
        createAvailabilityAlert: () async => true,
        deactivateAvailabilityAlert: outcome == 'pendiente' ? null : () {
          calls++;
          return pending.future;
        },
      )));
      await tester.scrollUntilVisible(find.text('Avisar disponibilidad'), 200);
      await tester.tap(find.text('Avisar disponibilidad'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aviso activo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('¿Estás seguro'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('Aviso activo'), findsOneWidget);
      await tester.tap(find.text('Aviso activo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aceptar'));
      await tester.pump();
      if (outcome == 'pendiente') {
        expect(find.textContaining('Tu aviso sigue activo'), findsOneWidget);
      } else {
        expect(calls, 1);
        expect(find.text('Aviso activo'), findsOneWidget);
        expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Aceptar')).onPressed, isNull);
        if (outcome == 'error') {
          pending.completeError(Exception('sin conexión'));
        } else {
          pending.complete();
        }
        await tester.pumpAndSettle();
        expect(find.text('Aviso activo'), outcome == 'éxito' ? findsNothing : findsOneWidget);
        if (outcome == 'error') {
          expect(find.textContaining('No se pudo desactivar'), findsOneWidget);
        }
      }
    });
  }

  for (final outcome in ['nuevo', 'existente', 'error']) {
    testWidgets('botón activo solo tras confirmación $outcome', (tester) async {
      await tester.pumpWidget(MaterialApp(home: PlaceDetailsScreen(
        place: station,
        onDirections: () {},
        onDestinationSelected: (_) {},
        createAvailabilityAlert: () async {
          if (outcome == 'error') {
            throw const AvailabilityAlertException('Sin conexión');
          }
          return outcome == 'nuevo';
        },
      )));
      await tester.scrollUntilVisible(find.text('Avisar disponibilidad'), 200);
      await tester.tap(find.text('Avisar disponibilidad'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      if (outcome == 'error') {
        expect(find.text('Aviso activo'), findsNothing);
        expect(find.text('Avisar disponibilidad'), findsOneWidget);
      } else {
        expect(find.text('Aviso activo'), findsOneWidget);
        expect(find.byIcon(Icons.notifications_active), findsOneWidget);
        final button = tester.widget<OutlinedButton>(find.widgetWithText(
          OutlinedButton, 'Aviso activo'));
        expect(button.onPressed, isNotNull);
      }
    });
  }

  const chargingPoint = MapPlace(
    id: 'charging_1',
    name: 'Punto de carga',
    position: LatLng(41.4, 2.1),
    kind: PlaceKind.charger,
    available: false,
  );
  for (final (place, kind) in [
    (station, 'bike'),
    (chargingPoint, 'charging'),
  ]) {
    for (final code in [200, 201]) {
      test('registra FID antes de alta de tipo $kind y acepta $code', () async {
        final paths = <String>[];
        final client = MockClient((request) async {
          paths.add(request.url.path);
          expect(request.headers['Authorization'], 'Bearer access');
          if (paths.length == 1) {
            expect(jsonDecode(request.body), {'fid': 'real-fid'});
            return http.Response('', 201);
          }
          expect(jsonDecode(request.body), {'kind': kind, 'point_id': place.id});
          return http.Response(jsonEncode({
            'id': 42, 'kind': kind, 'point_id': place.id, 'active': true,
          }), code);
        });
        final api = ApiAvailabilityAlerts(baseUrl: Uri.parse('http://localhost:8080'),
          accessToken: 'access', client: client, sessions: SessionStore(),
          installationId: () async => 'real-fid');
        expect(await api.create(place), code == 201);
        expect(paths, ['/api/auth/fcm-installation/', '/api/v1/stations/availability-alerts/']);
      });
    }
  }
  for (final count in <int?>[3, null]) {
    test('rechaza el alta de bicis con disponibilidad $count', () async {
      final place = MapPlace(
        id: station.id,
        name: station.name,
        position: station.position,
        kind: PlaceKind.bikeStation,
        availableBikes: count,
      );
      final api = ApiAvailabilityAlerts(
        baseUrl: Uri.parse('http://localhost'),
        accessToken: 'access',
        installationId: () async => fail('No debe registrar ninguna instalación'),
      );
      addTearDown(api.dispose);
      await expectLater(
        api.create(place),
        throwsA(isA<AvailabilityAlertException>()),
      );
    });
  }
  for (final failureAt in [1, 2]) {
    test('error HTTP en paso $failureAt no confirma alta', () async {
      var calls = 0;
      final api = ApiAvailabilityAlerts(baseUrl: Uri.parse('http://localhost'),
        accessToken: 'access', sessions: SessionStore(),
        installationId: () async => 'fid',
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', calls == failureAt ? 400 : 201);
        }));
      await expectLater(api.create(station), throwsA(isA<AvailabilityAlertException>()));
      expect(calls, failureAt);
    });
  }
  test('invitado no accede a Firebase ni a API', () async {
    final api = ApiAvailabilityAlerts(baseUrl: Uri.parse('http://localhost'),
      accessToken: 'guest', isGuest: true,
      installationId: () async => throw StateError('no debe llamarse'));
    await expectLater(api.create(station), throwsA(isA<AvailabilityAlertException>()));
    api.dispose();
  });
  testWidgets('bloquea doble envío y confirma solo después de éxito', (tester) async {
    final result = Completer<bool>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      TextButton(onPressed: () => showAvailabilityAlertEntry(context, station,
        createAlert: () { calls++; return result.future; }), child: const Text('Abrir')))));
    await tester.tap(find.text('Abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Creando aviso…'), findsOneWidget);
    expect(find.text('Aviso creado correctamente.'), findsNothing);
    expect(find.text('Reintentar'), findsNothing);
    expect(calls, 1);
    result.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Aviso creado correctamente.'), findsOneWidget);
  });
  testWidgets('error permite reintentar y distingue aviso existente', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      TextButton(onPressed: () => showAvailabilityAlertEntry(context, station,
        createAlert: () async {
          if (++calls == 1) throw const AvailabilityAlertException('Sin conexión');
          return false;
        }), child: const Text('Abrir')))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Aviso creado correctamente.'), findsNothing);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Ya tienes un aviso activo para esta estación.'), findsOneWidget);
  });
}
