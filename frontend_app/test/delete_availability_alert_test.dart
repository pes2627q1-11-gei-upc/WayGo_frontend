import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_availability_alerts.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/models/availability_alert.dart';
import 'package:waygo/ui/screens/availability_notifications_screen.dart';

const alert = PendingAvailabilityAlert(id: 42, pointId: 'bicing_1',
  pointName: 'Bicing 1', kind: 'bike');
const other = PendingAvailabilityAlert(id: 43, pointId: 'ambici_2',
  pointName: 'AMBici 2', kind: 'bike');

void main() {
  for (final status in [204, 404, 401, 403, 500]) {
    test('DELETE autenticado respuesta $status', () async {
      final api = ApiAvailabilityAlerts(
        baseUrl: Uri.parse('http://localhost'), accessToken: 'access',
        sessions: SessionStore(),
        client: MockClient((request) async {
          expect(request.method, 'DELETE');
          expect(request.url.path, '/api/v1/stations/availability-alerts/42/');
          expect(request.headers['Authorization'], 'Bearer access');
          return http.Response('', status);
        }),
      );
      if (status == 204 || status == 404) {
        await api.delete(alert.id);
      } else {
        await expectLater(api.delete(alert.id), throwsA(isA<AvailabilityAlertException>()));
      }
    });
  }

  testWidgets('papelera confirma, bloquea envío y elimina solo la tarjeta elegida', (tester) async {
    final result = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      onViewStation: (_) {},
      loadAlerts: () async => [const AvailabilityAlert.pending(alert), const AvailabilityAlert.pending(other)],
      onDeleteAlert: (selected) {
        expect(selected.id, 42);
        calls++;
        return result.future;
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Desactivar aviso').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.byTooltip('Desactivar aviso').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pump();
    expect(calls, 1);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Aceptar')).onPressed, isNull);
    expect(find.text('Bicing 1'), findsNWidgets(2));
    result.complete();
    await tester.pumpAndSettle();
    expect(find.text('Bicing 1'), findsNothing);
    expect(find.text('AMBici 2'), findsOneWidget);
    expect(find.text('Ver detalles ›'), findsOneWidget);
  });

  testWidgets('elimina aviso recibido directamente sin diálogo', (tester) async {
    var calls = 0;
    const deliveredAlert = AvailabilityAlert.pending(
      PendingAvailabilityAlert(id: 42, pointId: 'bicing_1', pointName: 'Bicing 1', kind: 'bike', delivered: true),
      status: AvailabilityAlertStatus.available,
    );
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      onViewStation: (_) {},
      loadAlerts: () async => [deliveredAlert],
      onDeleteAlert: (selected) async {
        expect(selected.id, 42);
        calls++;
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar aviso'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Todavía no tienes avisos activos'), findsOneWidget);
  });

  testWidgets('error conserva tarjeta y permite reintentar hasta lista vacía', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: NotificationsScreen(
      onViewStation: (_) {},
      loadAlerts: () async => [const AvailabilityAlert.pending(alert)],
      onDeleteAlert: (_) async {
        if (++calls == 1) throw Exception('sin conexión');
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Desactivar aviso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo desactivar'), findsOneWidget);
    expect(find.text('Bicing 1'), findsNWidgets(2));
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Todavía no tienes avisos activos'), findsOneWidget);
  });
}
