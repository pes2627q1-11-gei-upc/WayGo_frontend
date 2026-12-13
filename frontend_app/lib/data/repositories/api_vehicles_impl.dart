import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/vehicles.dart';
import '../../domain/models/vehicle.dart';
import '../../domain/models/license_plate.dart';
import 'session_store.dart';

class ApiVehiclesImpl implements Vehicles {
  ApiVehiclesImpl({
    required this.baseUrl,
    required this.accessToken,
    http.Client? client,
    SessionStore? sessionStore,
  }) : _client = client ?? http.Client(),
       _session = sessionStore ?? SessionStore.instance;
  final Uri baseUrl;
  final String accessToken;
  final http.Client _client;
  final SessionStore _session;

  Future<http.Response> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final response = await _session
          .authorized(baseUrl, accessToken, (token) async {
            final request = http.Request(
              method,
              baseUrl.resolve('/api/v1/vehicles/$path'),
            );
            request.headers.addAll({
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            });
            if (body != null) request.body = jsonEncode(body);
            return http.Response.fromStream(await _client.send(request));
          }, write: method != 'GET')
          .timeout(const Duration(seconds: 20));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (response.statusCode == 401) {
        throw const VehiclesException(
          'Tu sesión ha caducado. Vuelve a iniciar sesión.',
        );
      }
      if (response.statusCode == 403) {
        throw const VehiclesException(
          'Inicia sesión con una cuenta registrada para gestionar vehículos.',
        );
      }
      if (response.statusCode == 400) {
        final data = jsonDecode(response.body);
        if (data is Map && data.containsKey('license_plate')) {
          throw const VehiclesException(
            'Revisa la matrícula. Puede estar registrada con otro modelo.',
          );
        }
        throw const VehiclesException(
          'Revisa los datos del vehículo e inténtalo de nuevo.',
        );
      }
      if (response.statusCode == 404) {
        throw const VehiclesException(
          'El vehículo ya no está disponible. Actualiza la lista.',
        );
      }
      if (response.statusCode == 503) {
        throw const VehiclesException(
          'El catálogo no está disponible. Inténtalo de nuevo.',
        );
      }
      throw const VehiclesException(
        'No se pudo completar la operación. Inténtalo de nuevo.',
      );
    } on VehiclesException {
      rethrow;
    } on SessionRejected {
      throw const VehiclesException(
        'Tu sesión ha caducado. Vuelve a iniciar sesión.',
      );
    } catch (_) {
      throw const VehiclesException(
        'No se pudo conectar. Comprueba la conexión e inténtalo de nuevo.',
      );
    }
  }

  @override
  Future<List<Vehicle>> list() async {
    final data = jsonDecode((await _request('GET', '')).body);
    // Admite también el formato paginado de Django REST Framework.
    final rows = data is List
        ? data
        : (data as Map<String, dynamic>)['results'] as List;
    return rows
        .map((row) => Vehicle.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  @override
  Future<List<VehicleMake>> catalog() async {
    final data = jsonDecode(
      (await _request('GET', 'makes/')).body,
    ) as Map<String, dynamic>;
    final makes = (data['makes'] as List)
        .map(
          (row) => VehicleMake(
            name: row['name'] as String,
            models: List<String>.from(row['models'] as List),
          ),
        )
        .where((make) => make.models.isNotEmpty)
        .toList();
    makes.sort((a, b) => a.name.compareTo(b.name));
    return makes;
  }

  @override
  Future<Vehicle> register({
    required String licensePlate,
    required String brand,
    required String model,
    VehicleSpecs specs = const VehicleSpecs(),
  }) async {
    final error = validateLicensePlate(licensePlate);
    if (error != null) throw VehiclesException(error);
    final specsError = specs.validate();
    if (specsError != null) throw VehiclesException(specsError);
    return Vehicle.fromJson(
      jsonDecode(
        (await _request(
          'POST',
          '',
          body: {
            'license_plate': normalizeLicensePlate(licensePlate),
            'brand': brand,
            'model': model,
            ...specs.toJson(),
          },
        )).body,
      ) as Map<String, dynamic>,
    );
  }

  @override
  Future<Vehicle> select(String licensePlate) async => Vehicle.fromJson(
    jsonDecode(
      (await _request(
        'POST',
        'select/',
        body: {'license_plate': licensePlate},
      )).body,
    ) as Map<String, dynamic>,
  );

  @override
  Future<void> delete(String licensePlate) async {
    await _request('DELETE', '${Uri.encodeComponent(licensePlate)}/');
  }

  void dispose() => _client.close();
}
