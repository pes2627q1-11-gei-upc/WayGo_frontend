import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/data/repositories/api_favorites_impl.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/adapters/favorites.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/controllers/favorites_bloc.dart';
import 'package:waygo/ui/screens/favorites_screen.dart';
import 'package:waygo/ui/widgets/favorites/favorite_place_button.dart';

const point = MapPlace(
  id: 'bicing-165',
  name: 'Bicing 165',
  position: LatLng(41.4, 2.2),
  kind: PlaceKind.bikeStation,
);
http.Response json(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
Map<String, dynamic> favorite(int id, String pointId, String type) => {
  'id': id,
  'point': {'point_id': pointId, 'type': type},
  'added_at': '2026-11-22T18:00:00Z',
};
Map<String, dynamic> details(String id) => {
  'type': 'Feature',
  'geometry': {
    'type': 'Point',
    'coordinates': [2.2, 41.4],
  },
  'properties': {
    'point_id': id,
    'name': 'Punto $id',
    'system': 'Bicing',
    'capacity': 20,
    'available_electric_bikes': 2,
    'available_mechanical_bikes': 3,
    'available_slots': 15,
    'operational': true,
    'chargers': [],
  },
};
ApiFavoritesImpl api(Future<http.Response> Function(http.Request) handler) =>
    ApiFavoritesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      accessToken: 'test-token',
      client: MockClient(handler),
      sessionStore: SessionStore(),
    );

void main() {
  test('envía point_id, token y valida la confirmación', () async {
    final source = api((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/favorites/');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(jsonDecode(request.body), {'point': point.id});
      return json({'id': 9, 'point': point.id}, 201);
    });
    await source.save(point);
  });
  test('solo reconoce el duplicado específico como ya guardado', () async {
    await api(
      (_) async => json({
        'point': ['Ya existe en la lista de favoritos.'],
      }, 400),
    ).save(point);
    await expectLater(
      api(
        (_) async => json({
          'point': ['Invalid pk'],
        }, 400),
      ).save(point),
      throwsA(isA<FavoritesException>()),
    );
  });
  test('lista bicicletas y cargadores con sus detalles y borra por id del favorito', () async {
    final deleted = <String>[];
    final source = api((r) async {
      if (r.method == 'DELETE') {
        deleted.add(r.url.path);
        return http.Response('', 204);
      }
      if (r.url.path == '/api/v1/favorites/') {
        return json([
          favorite(18, point.id, 'bike_station'),
          favorite(29, 'ev-55', 'charging_point'),
        ]);
      }
      return json(details(r.url.pathSegments.where((s) => s.isNotEmpty).last));
    });
    final rows = await source.list();
    expect(rows.map((p) => p.kind), [PlaceKind.bikeStation, PlaceKind.charger]);
    expect(rows.first.position, point.position);
    expect(rows.first.availableBikes, 5);
    await source.remove(rows.first);
    expect(deleted, ['/api/v1/favorites/18/']);
  });
  test('paginación conserva el orden y no omite resultados', () async {
    final source = api((r) async {
      if (r.url.path == '/api/v1/favorites/') {
        return r.url.query.isEmpty
            ? json({
                'results': [favorite(1, 'a', 'bike_station')],
                'next': '/api/v1/favorites/?page=2',
              })
            : json({
                'results': [favorite(2, 'b', 'charging_point')],
                'next': null,
              });
      }
      return json(details(r.url.pathSegments.where((s) => s.isNotEmpty).last));
    });
    expect((await source.list()).map((p) => p.id), ['a', 'b']);
  });
  test('rechaza paginación externa sin transmitir el token', () async {
    var count = 0;
    final source = api((r) async {
      count++;
      expect(r.url.host, 'localhost');
      return json({
        'results': [],
        'next': 'https://other.example/api/v1/favorites/',
      });
    });
    await expectLater(source.list(), throwsA(isA<FavoritesException>()));
    expect(count, 1);
  });
  test('un detalle inexistente o inválido no inventa coordenadas', () async {
    for (final response in [
      http.Response('{}', 404),
      json({'wrong': true}),
    ]) {
      final source = api(
        (r) async => r.url.path == '/api/v1/favorites/'
            ? json([favorite(1, point.id, 'bike_station')])
            : response,
      );
      await expectLater(source.list(), throwsA(isA<FavoritesException>()));
    }
  });
  for (final status in [401, 403, 500]) {
    test('HTTP $status no marca el punto como guardado', () async {
      final bloc = FavoritesBloc(api((_) async => json({}, status)));
      expect(await bloc.setFavorite(point, true), false);
      expect(bloc.contains(point), false);
      expect(bloc.error, isNotEmpty);
      bloc.dispose();
    });
  }
  test('borrado fallido conserva la lista y 404 permite recuperarse', () async {
    var status = 500;
    final source = api((r) async {
      if (r.method == 'DELETE') return http.Response('', status);
      if (r.url.path == '/api/v1/favorites/') {
        return json([favorite(1, point.id, 'bike_station')]);
      }
      return json(details(point.id));
    });
    final bloc = FavoritesBloc(source);
    await bloc.load();
    expect(await bloc.setFavorite(point, false), false);
    expect(bloc.places, hasLength(1));
    status = 404;
    expect(await bloc.setFavorite(point, false), true);
    expect(bloc.places, isEmpty);
    bloc.dispose();
  });
  test('rechaza respuesta de guardado incorrecta y desconexión', () async {
    for (final source in [
      api((_) async => json({'id': 1, 'point': 'otro'}, 201)),
      api((_) async => throw http.ClientException('offline')),
    ]) {
      await expectLater(source.save(point), throwsA(isA<FavoritesException>()));
    }
  });
  testWidgets('corazón carga el estado, reintenta y permite eliminar', (
    tester,
  ) async {
    var saves = 0;
    var deletes = 0;
    final pending = Completer<http.Response>();
    final bloc = FavoritesBloc(
      api((r) async {
        if (r.method == 'GET') return json([]);
        if (r.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        saves++;
        if (saves == 1) return json({}, 500);
        return pending.future;
      }),
    );
    addTearDown(bloc.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FavoritePlaceButton(place: point, bloc: bloc),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(bloc.contains(point), false);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );
    pending.complete(json({'id': 4, 'point': point.id}, 201));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(saves, 2);
    expect(deletes, 1);
    expect(bloc.contains(point), false);
  });
  testWidgets('lista real no muestra banner ni datos ficticios', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FavoritesScreen(
          source: api(
            (r) async => r.url.path == '/api/v1/favorites/'
                ? json([favorite(1, point.id, 'bike_station')])
                : json(details(point.id)),
          ),
          onDestinationSelected: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Demostración'), findsNothing);
    expect(find.text('1 ubicación guardada'), findsOneWidget);
    expect(find.textContaining('Eixample'), findsNothing);
  });
}
