import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_map_places_impl.dart';
import 'package:waygo/domain/adapters/map_places.dart';
import 'package:waygo/domain/models/map_place.dart';

const viewport = MapViewport(2.12, 41.38, 2.20, 41.42);

Map<String, Object?> feature(Map<String, Object?> properties) => {
  'type': 'Feature',
  'geometry': {
    'type': 'Point',
    'coordinates': [2.1744, 41.4036],
  },
  'properties': properties,
};

http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

void main() {
  test('consulta ambas listas con el bbox y lee coordenadas GeoJSON', () async {
    final paths = <String>[];
    final api = ApiMapPlacesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((request) async {
        paths.add(request.url.path);
        expect(request.url.queryParameters['in_bbox'], viewport.bbox);
        if (request.url.path.endsWith('/charging-points/')) {
          return jsonResponse({
            'type': 'FeatureCollection',
            'features': [
              feature({
                'point_id': 'CP-BCN-001',
                'status': 'OPEN',
                'speed_category': 'Fast',
                'current_type': 'DC',
              }),
            ],
          });
        }
        return jsonResponse({
          'type': 'FeatureCollection',
          'features': [
            feature({
              'point_id': 'BIKE-BCN-001',
              'system': 'Bicing',
              'operational': true,
              'has_available_bikes': true,
            }),
          ],
        });
      }),
    );

    final places = await api.getPlaces(viewport);
    expect(
      paths,
      containsAll([
        '/api/v1/stations/charging-points/',
        '/api/v1/stations/bike-stations/',
      ]),
    );
    expect(places, hasLength(2));
    expect(places.first.kind, PlaceKind.charger);
    expect(places.first.currentType, 'DC');
    expect(places.first.speedCategory, 'Fast');
    expect(places.first.hasAvailability, isTrue);
    expect(places.first.position.latitude, 41.4036);
    expect(places.first.position.longitude, 2.1744);
    expect(places.last.kind, PlaceKind.bikeStation);
    expect(places.last.name, 'Estación de bicicletas BIKE-BCN-001');
    expect(places.last.availabilityText, 'Estación operativa');
    expect(places.last.hasAvailability, isTrue);
  });

  test(
    'consulta la ficha correcta y muestra campos reales del cargador',
    () async {
      final api = ApiMapPlacesImpl(
        baseUrl: Uri.parse('http://localhost:8080'),
        client: MockClient((request) async {
          expect(
            request.url.path,
            '/api/v1/stations/charging-points/CP-BCN-001/',
          );
          return jsonResponse(
            feature({
              'point_id': 'CP-BCN-001',
              'name': 'Endolla BCN - Sagrada Familia',
              'address': 'Carrer de Mallorca, 401, Barcelona',
              'number_of_chargers': 2,
              'status': 'OPEN',
              'speed_category': 'Fast',
              'current_type': 'DC',
              'chargers': [
                {
                  'charger_id': 'CHG-001A',
                  'power': 50.0,
                  'price': 0.45,
                  'schedule': '24/7',
                  'charger_type': {
                    'charger_id': 'CCS2',
                    'name': 'CCS2 (Combo 2)',
                  },
                },
              ],
            }),
          );
        }),
      );
      const selected = MapPlace(
        id: 'CP-BCN-001',
        name: 'Punto de carga',
        position: _testPosition,
        kind: PlaceKind.charger,
      );
      final details = await api.getPlace(selected);
      expect(details?.name, 'Endolla BCN - Sagrada Familia');
      expect(details?.summary, contains('2 cargadores'));
      expect(details?.details, contains('CCS2 (Combo 2) · 50.0 kW · 24/7'));
      expect(details?.availabilityText, 'Punto abierto');
      expect(details?.infoSections.last.fields['Conector'], 'CCS2 (Combo 2)');
      expect(
        details?.infoSections.last.fields['Precio'],
        '0.45 (unidad no indicada)',
      );
    },
  );

  test(
    'muestra bicicletas eléctricas, mecánicas y anclajes en la ficha',
    () async {
      final api = ApiMapPlacesImpl(
        baseUrl: Uri.parse('http://localhost:8080'),
        client: MockClient((request) async {
          expect(
            request.url.path,
            '/api/v1/stations/bike-stations/BIKE-BCN-001/',
          );
          return jsonResponse(
            feature({
              'point_id': 'BIKE-BCN-001',
              'name': 'Bicing - Parc de la Ciutadella',
              'address': 'Passeig de Picasso, 1, Barcelona',
              'system': 'Bicing',
              'capacity': 20,
              'available_electric_bikes': 6,
              'available_mechanical_bikes': 10,
              'available_slots': 4,
              'operational': true,
              'last_updated': '2026-10-26T08:22:42Z',
            }),
          );
        }),
      );
      const selected = MapPlace(
        id: 'BIKE-BCN-001',
        name: 'Estación',
        position: _testPosition,
        kind: PlaceKind.bikeStation,
      );
      final details = await api.getPlace(selected);
      expect(details?.name, 'Bicing - Parc de la Ciutadella');
      expect(
        details?.summary,
        '6 eléctricas · 10 mecánicas · 4 anclajes libres',
      );
      expect(details?.details, contains('Capacidad: 20 plazas'));
      expect(details?.infoSections.single.fields['Bicicletas mecánicas'], '10');
      expect(details?.infoSections.single.fields['Anclajes disponibles'], '4');
    },
  );
  test('distingue 404 de error y formato inválido', () async {
    const selected = MapPlace(
      id: 'BIKE-BCN-001',
      name: 'Estación',
      position: _testPosition,
      kind: PlaceKind.bikeStation,
    );
    final missing = ApiMapPlacesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient(
        (_) async => jsonResponse({'detail': 'No existe'}, 404),
      ),
    );
    expect(await missing.getPlace(selected), isNull);

    final invalid = ApiMapPlacesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((_) async => jsonResponse({'unexpected': true})),
    );
    expect(() => invalid.getPlaces(viewport), throwsFormatException);
  });
}

const _testPosition = LatLng(41.4036, 2.1744);
