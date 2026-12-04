import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_map_place_search_impl.dart';
import 'package:waygo/domain/models/map_place.dart';

void main() {
  test('envía la búsqueda y convierte los resultados de la API', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/stations/search/');
      expect(request.url.queryParameters['q'], 'Plaça & Sants');

      return http.Response(
        '''
[
  {
    "point_id": "bike_1", "kind": "bike_station", "name": "Plaça de Sants",
    "address": "Plaça de Sants, 1", "latitude": 41.378, "longitude": 2.141
  },
  {
    "point_id": "ev_1", "kind": "charging_point", "name": "Recarga Sants",
    "address": "Carrer de Sants, 2", "latitude": 41.379, "longitude": 2.142
  },
  {"kind": "unknown"}
]
''',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);

    final api = ApiMapPlaceSearchImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: client,
    );
    final results = await api.search('Plaça & Sants');

    expect(results.map((place) => place.kind), [
      PlaceKind.bikeStation,
      PlaceKind.charger,
    ]);
    final bike = results.first;
    expect(bike.name, 'Plaça de Sants');
    expect(bike.address, 'Plaça de Sants, 1');
    expect([bike.position.latitude, bike.position.longitude], [41.378, 2.141]);
  });
}
