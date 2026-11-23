import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/favorites.dart';
import '../../domain/models/map_place.dart';
import 'api_map_places_impl.dart';
import 'session_store.dart';

class ApiFavoritesImpl implements Favorites {
  ApiFavoritesImpl({
    required this.baseUrl,
    required this.accessToken,
    http.Client? client,
    SessionStore? sessionStore,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _session = sessionStore ?? SessionStore.instance;

  final Uri baseUrl;
  final String accessToken;
  final http.Client _client;
  final bool _ownsClient;
  final SessionStore _session;
  final _favoriteIds = <String, int>{};

  void dispose() {
    if (_ownsClient) _client.close();
  }

  Future<http.Response> _request(
    String method,
    Uri uri, {
    String? point,
  }) async {
    if (accessToken.trim().isEmpty) {
      throw const FavoritesException('Inicia sesión para gestionar favoritos.');
    }
    try {
      final response = await _session
          .authorized(baseUrl, accessToken, (token) async {
            final request = http.Request(method, uri)
              ..headers.addAll({
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              });
            if (point != null) request.body = jsonEncode({'point': point});
            return http.Response.fromStream(await _client.send(request));
          })
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) throw SessionRejected();
      if (response.statusCode == 403) {
        throw const FavoritesException(
          'Inicia sesión con una cuenta registrada para gestionar favoritos.',
        );
      }
      return response;
    } on SessionRejected {
      throw const FavoritesException(
        'Tu sesión ha caducado. Vuelve a iniciar sesión.',
      );
    } on FavoritesException {
      rethrow;
    } on TimeoutException {
      throw const FavoritesException(
        'El servidor tarda en responder. Inténtalo de nuevo.',
      );
    } catch (_) {
      throw const FavoritesException(
        'No se pudo conectar. Comprueba la conexión e inténtalo de nuevo.',
      );
    }
  }

  @override
  Future<List<MapPlace>> list() async {
    final rows = <Map<String, dynamic>>[];
    final visited = <String>{};
    Uri? next = baseUrl.resolve('/api/v1/favorites/');
    while (next != null) {
      // Nunca reenviamos el token a un enlace de paginación externo.
      if (next.origin != baseUrl.origin ||
          next.path != '/api/v1/favorites/' ||
          !visited.add(next.toString())) {
        throw const FavoritesException(
          'La paginación de favoritos no es válida.',
        );
      }
      final response = await _request('GET', next);
      if (response.statusCode != 200) {
        throw const FavoritesException(
          'No se pudieron cargar los favoritos. Inténtalo de nuevo.',
        );
      }
      try {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final List page;
        if (data is List) {
          page = data;
          next = null;
        } else if (data is Map && data['results'] is List) {
          page = data['results'] as List;
          final link = data['next'];
          if (link != null && link is! String) throw const FormatException();
          next = link == null ? null : baseUrl.resolve(link as String);
        } else {
          throw const FormatException();
        }
        for (final row in page) {
          rows.add(Map<String, dynamic>.from(row as Map));
        }
      } catch (_) {
        throw const FavoritesException(
          'La respuesta de favoritos no es válida.',
        );
      }
    }
    final ids = <String, int>{};
    final places = <MapPlace>[];
    final points = ApiMapPlacesImpl(baseUrl: baseUrl, client: _client);
    for (final row in rows) {
      final value = row['point'];
      if (row['id'] is! int || value is! Map || value['point_id'] is! String) {
        throw const FavoritesException(
          'Faltan datos de un favorito. Inténtalo de nuevo.',
        );
      }
      final kind = switch (value['type']) {
        'bike_station' => PlaceKind.bikeStation,
        'charging_point' => PlaceKind.charger,
        _ => null,
      };
      if (kind == null) {
        throw const FavoritesException(
          'Hay un favorito con un tipo de punto no reconocido.',
        );
      }
      try {
        // El listado no incluye coordenadas. Reutilizamos el detalle real del mapa.
        final place = await points.getById(
          value['point_id'] as String,
          kind,
        );
        if (place == null) {
          throw const FavoritesException(
            'Uno de los puntos guardados ya no está disponible. Actualiza la lista.',
          );
        }
        if (ids.containsKey(favoriteKey(place))) throw const FormatException();
        ids[favoriteKey(place)] = row['id'] as int;
        places.add(place);
      } on FavoritesException {
        rethrow;
      } catch (_) {
        throw const FavoritesException(
          'No se pudo consultar la información de los puntos favoritos. Inténtalo de nuevo.',
        );
      }
    }
    _favoriteIds
      ..clear()
      ..addAll(ids);
    return places;
  }

  @override
  Future<void> remove(MapPlace place) async {
    if (!_favoriteIds.containsKey(favoriteKey(place))) await list();
    final id = _favoriteIds[favoriteKey(place)];
    if (id == null) return; // Ya no figura entre los favoritos del usuario.
    final response = await _request(
      'DELETE',
      baseUrl.resolve('/api/v1/favorites/$id/'),
    );
    if (response.statusCode != 204 && response.statusCode != 404) {
      throw const FavoritesException(
        'No se pudo quitar el favorito. Inténtalo de nuevo.',
      );
    }
    _favoriteIds.remove(favoriteKey(place));
  }

  @override
  Future<void> save(MapPlace place) async {
    final response = await _request(
      'POST',
      baseUrl.resolve('/api/v1/favorites/'),
      point: place.id,
    );
    if (response.statusCode == 400) {
      try {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map &&
            data['point'] is List &&
            (data['point'] as List).contains(
              'Ya existe en la lista de favoritos.',
            )) {
          _favoriteIds.remove(favoriteKey(place));
          return;
        }
      } catch (_) {
        /* El resto de errores no confirma ningún guardado. */
      }
      throw const FavoritesException(
        'El punto no se pudo guardar. Actualiza su información e inténtalo de nuevo.',
      );
    }
    if (response.statusCode != 201) {
      throw const FavoritesException(
        'No se pudo guardar el favorito. Inténtalo de nuevo.',
      );
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map || data['id'] is! int || data['point'] != place.id) {
        throw const FormatException();
      }
      _favoriteIds[favoriteKey(place)] = data['id'] as int;
    } catch (_) {
      throw const FavoritesException(
        'No se pudo confirmar el guardado. Inténtalo de nuevo.',
      );
    }
  }
}
