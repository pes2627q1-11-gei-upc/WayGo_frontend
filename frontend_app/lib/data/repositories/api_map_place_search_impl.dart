import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/adapters/map_place_search.dart';
import '../../domain/models/map_place.dart';

class ApiMapPlaceSearchImpl implements MapPlaceSearch {
  ApiMapPlaceSearchImpl({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  final Uri baseUrl;
  final http.Client _client;
  final bool _ownsClient;

  @override
  Future<List<MapPlace>> search(String query) async {
    final uri = baseUrl
        .resolve('/api/v1/stations/search/')
        .replace(queryParameters: {'q': query});
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('Error en la búsqueda (HTTP ${response.statusCode}).');
    }

    final rows = jsonDecode(utf8.decode(response.bodyBytes));
    if (rows is! List) {
      throw const FormatException('Se esperaba una lista de ubicaciones.');
    }
    return rows.map(_parsePlace).nonNulls.toList();
  }

  MapPlace? _parsePlace(Object? row) {
    if (row is! Map<String, dynamic>) {
      throw const FormatException('Ubicación no válida.');
    }
    final id = row['point_id'];
    final name = row['name'];
    final address = row['address'];
    final latitude = row['latitude'];
    final longitude = row['longitude'];
    final kind = switch (row['kind']) {
      'bike_station' => PlaceKind.bikeStation,
      'charging_point' => PlaceKind.charger,
      'unknown' => null,
      _ => throw const FormatException('Tipo de ubicación no válido.'),
    };
    if (kind == null) return null;
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        latitude is! num ||
        !latitude.isFinite ||
        latitude.abs() > 90 ||
        longitude is! num ||
        !longitude.isFinite ||
        longitude.abs() > 180) {
      throw const FormatException('Faltan datos válidos de la ubicación.');
    }
    return MapPlace(
      id: id,
      name: name,
      address: address is String ? address : null,
      position: LatLng(latitude.toDouble(), longitude.toDouble()),
      kind: kind,
    );
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
