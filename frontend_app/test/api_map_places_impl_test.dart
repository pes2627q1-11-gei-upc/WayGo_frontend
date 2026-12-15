import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_map_places_impl.dart';
import 'package:waygo/domain/adapters/map_places.dart';
import 'package:waygo/domain/models/map_filters.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/models/vehicle.dart';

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
    expect(places.first.summary, 'DC · Rápido');
    expect(places.first.position.latitude, 41.4036);
    expect(places.first.position.longitude, 2.1744);
    expect(places.last.kind, PlaceKind.bikeStation);
    expect(places.last.name, 'Estación de bicicletas BIKE-BCN-001');
    expect(places.last.availabilityText, 'Estación operativa');
  });

  test('envía filtros combinados al listado de cargadores', () async {
    final requests = <Uri>[];
    final api = ApiMapPlacesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((request) async {
        requests.add(request.url);
        return jsonResponse({'type': 'FeatureCollection', 'features': []});
      }),
    );

    await api.getPlaces(
      viewport,
      filters: const MapFilters(
        fastDcOnly: true,
        availableOnly: true,
        vehicle: VehicleSpecs(maxDcPowerKw: 50),
      ),
    );
    expect(requests.single.path, '/api/v1/stations/charging-points/');
    expect(requests.single.queryParametersAll, {
      'in_bbox': [viewport.bbox],
      'current_type': ['DC', 'AC/DC'],
      'speed_category': ['Fast', 'Super-fast'],
      'charger_status': ['AVAILABLE'],
    });

    requests.clear();
    await api.getPlaces(
      viewport,
      filters: const MapFilters(
        fastDcOnly: true,
        charging: ChargingMapFilters(currents: {MapCurrentType.ac}),
      ),
    );
    expect(requests, isEmpty);
    api.dispose();
  });

  test('usa el catálogo y envía todos los filtros avanzados a su listado', () async {
    final requests = <Uri>[];
    final api = ApiMapPlacesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((request) async {
        requests.add(request.url);
        if (request.url.path.endsWith('/charger-types/')) {
          return jsonResponse([
            {'charger_id': 'IEC_62196_T2', 'name': 'Tipo 2'},
          ]);
        }
        return jsonResponse({'type': 'FeatureCollection', 'features': []});
      }),
    );

    final connector = (await api.getChargerTypes()).single;
    expect(requests.removeLast().path, '/api/v1/stations/charger-types/');
    expect(connector.id, 'IEC_62196_T2');
    expect(connector.name, 'Tipo 2');

    await api.getPlaces(
      viewport,
      filters: MapFilters(
        charging: ChargingMapFilters(
          currents: const {MapCurrentType.ac, MapCurrentType.mixed},
          speeds: const {MapChargeSpeed.fast, MapChargeSpeed.superFast},
          pointStatuses: const {MapPointStatus.open, MapPointStatus.unknown},
          connectorIds: {connector.id},
          chargerStatuses: const {MapChargerStatus.available, MapChargerStatus.reserved},
          minPower: 22.5,
          maxPrice: 0.6,
        ),
        bikes: const BikeMapFilters(
          systems: {MapBikeSystem.bicing, MapBikeSystem.ambici},
          operational: false,
          minElectricBikes: 1,
          minMechanicalBikes: 2,
          minSlots: 3,
        ),
      ),
    );
    expect(requests.map((uri) => uri.path), [
      '/api/v1/stations/charging-points/',
      '/api/v1/stations/bike-stations/',
    ]);
    expect(requests.first.queryParametersAll, {
      'in_bbox': [viewport.bbox],
      'current_type': ['AC', 'AC/DC'],
      'speed_category': ['Fast', 'Super-fast'],
      'status': ['OPEN', 'UNKNOWN'],
      'charger_type': ['IEC_62196_T2'],
      'charger_status': ['AVAILABLE', 'RESERVED'],
      'min_power': ['22.5'],
      'max_price': ['0.6'],
    });
    expect(requests.last.queryParametersAll, {
      'in_bbox': [viewport.bbox],
      'system': ['Bicing', 'AMBici'],
      'operational': ['false'],
      'min_electric_bikes': ['1'],
      'min_mechanical_bikes': ['2'],
      'min_slots': ['3'],
    });
  });

  test('une estaciones con bicis de cualquiera de los dos tipos', () async {
    final requests = <Uri>[];
    final api = ApiMapPlacesImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((request) async {
        requests.add(request.url);
        final electric = request.url.queryParameters.containsKey(
          'min_electric_bikes',
        );
        return jsonResponse({
          'type': 'FeatureCollection',
          'features': [
            feature({'point_id': 'both'}),
            feature({'point_id': electric ? 'electric' : 'mechanical'}),
          ],
        });
      }),
    );

    final places = await api.getPlaces(
      viewport,
      filters: const MapFilters(
        kinds: {PlaceKind.bikeStation},
        availableOnly: true,
      ),
    );
    expect(requests.map((uri) => uri.path), [
      '/api/v1/stations/bike-stations/',
      '/api/v1/stations/bike-stations/',
    ]);
    expect(requests.map((uri) => uri.queryParameters), [
      {
        'in_bbox': viewport.bbox,
        'operational': 'true',
        'min_electric_bikes': '1',
      },
      {
        'in_bbox': viewport.bbox,
        'operational': 'true',
        'min_mechanical_bikes': '1',
      },
    ]);
    expect(places.map((place) => place.id), ['both', 'electric', 'mechanical']);
    api.dispose();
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
                {
                  'charger_id': 'CHG-001B',
                  'power': 50.0,
                  'price': 0.45,
                  'schedule': '24/7',
                  'charger_type': {'name': 'CCS2 (Combo 2)'},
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
      expect(details?.infoSections, hasLength(1));
      expect(details?.infoSections.single.fields['Cargadores'], '2');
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
