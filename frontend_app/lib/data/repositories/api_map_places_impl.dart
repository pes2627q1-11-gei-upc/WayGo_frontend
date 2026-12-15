import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/adapters/map_places.dart';
import '../../domain/models/map_filters.dart';
import '../../domain/models/map_place.dart';

typedef _ChargerTariff = ({
  String? price,
  String? perKwh,
  String? perMinute,
  String? connectionFee,
  String? parkingFee,
  String? parkingGrace,
});

// Traduce el GeoJSON del backend a los datos que usa la pantalla.
class ApiMapPlacesImpl implements FilteredMapPlaces {
  ApiMapPlacesImpl({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  final Uri baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  static const _timeout = Duration(seconds: 12);
  static const currentValues = {
    MapCurrentType.ac: 'AC',
    MapCurrentType.dc: 'DC',
    MapCurrentType.mixed: 'AC/DC',
  };
  static const speedValues = {
    MapChargeSpeed.semiFast: 'Semi-fast',
    MapChargeSpeed.fast: 'Fast',
    MapChargeSpeed.superFast: 'Super-fast',
  };
  static const pointStatusValues = {
    MapPointStatus.open: 'OPEN',
    MapPointStatus.closed: 'CLOSE',
    MapPointStatus.unknown: 'UNKNOWN',
  };
  static const chargerStatusValues = {
    MapChargerStatus.available: 'AVAILABLE',
    MapChargerStatus.occupied: 'OCCUPIED',
    MapChargerStatus.reserved: 'RESERVED',
    MapChargerStatus.outOfOrder: 'OUT_OF_ORDER',
    MapChargerStatus.unknown: 'UNKNOWN',
  };
  static const bikeSystemValues = {
    MapBikeSystem.bicing: 'Bicing',
    MapBikeSystem.ambici: 'AMBici',
  };

  void dispose() {
    if (_ownsClient) _client.close();
  }

  @override
  Future<List<MapConnector>> getChargerTypes() async {
    final uri = baseUrl.resolve('/api/v1/stations/charger-types/');
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('No se pudo cargar el catálogo de conectores.');
    }

    final rows = jsonDecode(response.body);
    if (rows is! List) {
      throw const FormatException('El catálogo de conectores no es válido.');
    }
    final connectors = <MapConnector>[];
    for (final row in rows) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('El conector no es válido.');
      }
      final id = _string(row['charger_id']);
      final name = _string(row['name']);
      if (id == null || name == null) {
        throw const FormatException(
          'Falta el identificador o nombre del conector.',
        );
      }
      connectors.add(MapConnector(id, name));
    }
    connectors.sort((first, second) {
      return first.name.toLowerCase().compareTo(second.name.toLowerCase());
    });
    return connectors;
  }

  @override
  Future<List<MapPlace>> getPlaces(
    MapViewport viewport, {
    MapFilters filters = const MapFilters(),
  }) async {
    final requests = <Future<List<MapPlace>>>[];
    final allKinds = filters.kinds.isEmpty;
    final includeChargers =
        allKinds || filters.kinds.contains(PlaceKind.charger);
    final includeBikes =
        allKinds || filters.kinds.contains(PlaceKind.bikeStation);
    final hasChargingFilters = filters.hasChargingFilters;
    final hasBikeFilters = filters.bikes.isActive;

    if (includeChargers && (!hasBikeFilters || hasChargingFilters)) {
      final parameters = chargingParameters(filters);
      if (parameters != null) {
        requests.add(
          _getCollection(
            'charging-points',
            PlaceKind.charger,
            viewport,
            parameters,
          ),
        );
      }
    }
    if (includeBikes && (!hasChargingFilters || hasBikeFilters)) {
      for (final parameters in bikeParameters(filters)) {
        requests.add(
          _getCollection(
            'bike-stations',
            PlaceKind.bikeStation,
            viewport,
            parameters,
          ),
        );
      }
    }
    final responses = await Future.wait(requests);
    final placesById = <String, MapPlace>{};
    for (final group in responses) {
      for (final place in group) {
        final key = '${place.kind.name}:${place.id}';
        placesById[key] = place;
      }
    }
    return placesById.values.toList();
  }

  Map<String, Object>? chargingParameters(MapFilters filters) {
    final charging = filters.charging;
    final currents = MapCurrentType.values.toSet();
    final speeds = MapChargeSpeed.values.toSet();
    var chargerStatuses = charging.chargerStatuses;
    final vehicle = filters.vehicle;

    if (charging.currents.isNotEmpty) {
      currents.retainAll(charging.currents);
    }
    if (charging.speeds.isNotEmpty) {
      speeds.retainAll(charging.speeds);
    }
    if (filters.fastDcOnly) {
      currents.retainAll({MapCurrentType.dc, MapCurrentType.mixed});
      speeds.retainAll({MapChargeSpeed.fast, MapChargeSpeed.superFast});
    }
    if (vehicle != null) {
      final vehicleCurrents = <MapCurrentType>{};
      if (vehicle.supportsAc) {
        vehicleCurrents.add(MapCurrentType.ac);
      }
      if (vehicle.supportsDc) {
        vehicleCurrents.add(MapCurrentType.dc);
      }
      if (vehicleCurrents.isNotEmpty) {
        vehicleCurrents.add(MapCurrentType.mixed);
      }
      currents.retainAll(vehicleCurrents);
    }
    if (currents.isEmpty || speeds.isEmpty) return null;
    if (filters.availableOnly) {
      if (chargerStatuses.isNotEmpty &&
          !chargerStatuses.contains(MapChargerStatus.available)) {
        return null;
      }
      chargerStatuses = {MapChargerStatus.available};
    }

    final parameters = <String, Object>{};
    if (charging.currents.isNotEmpty ||
        currents.length != currentValues.length) {
      parameters['current_type'] = [
        for (final value in currents) currentValues[value]!,
      ];
    }
    if (charging.speeds.isNotEmpty || speeds.length != speedValues.length) {
      parameters['speed_category'] = [
        for (final value in speeds) speedValues[value]!,
      ];
    }
    if (charging.pointStatuses.isNotEmpty) {
      parameters['status'] = [
        for (final value in charging.pointStatuses) pointStatusValues[value]!,
      ];
    }
    if (charging.connectorIds.isNotEmpty) {
      parameters['charger_type'] = charging.connectorIds.toList();
    }
    if (chargerStatuses.isNotEmpty) {
      parameters['charger_status'] = [
        for (final value in chargerStatuses) chargerStatusValues[value]!,
      ];
    }
    if (charging.minPower != null) {
      parameters['min_power'] = charging.minPower.toString();
    }
    if (charging.maxPrice != null) {
      parameters['max_price'] = charging.maxPrice.toString();
    }
    return parameters;
  }

  List<Map<String, Object>> bikeParameters(MapFilters filters) {
    final bikes = filters.bikes;
    if (filters.availableOnly && bikes.operational == false) return [];

    final parameters = <String, Object>{};
    if (bikes.systems.isNotEmpty) {
      parameters['system'] = [
        for (final value in bikes.systems) bikeSystemValues[value]!,
      ];
    }
    if (filters.availableOnly) {
      parameters['operational'] = 'true';
    } else if (bikes.operational != null) {
      parameters['operational'] = bikes.operational.toString();
    }
    if (bikes.minElectricBikes != null) {
      parameters['min_electric_bikes'] = bikes.minElectricBikes.toString();
    }
    if (bikes.minMechanicalBikes != null) {
      parameters['min_mechanical_bikes'] = bikes.minMechanicalBikes.toString();
    }
    if (bikes.minSlots != null) {
      parameters['min_slots'] = bikes.minSlots.toString();
    }
    if (!filters.availableOnly ||
        (bikes.minElectricBikes ?? 0) > 0 ||
        (bikes.minMechanicalBikes ?? 0) > 0) {
      return [parameters];
    }
    // Las dos consultas hacen OR entre eléctricas y mecánicas. Ambas
    // conservan el resto de criterios seleccionados.
    return [
      {...parameters, 'min_electric_bikes': '1'},
      {...parameters, 'min_mechanical_bikes': '1'},
    ];
  }

  Future<List<MapPlace>> _getCollection(
    String path,
    PlaceKind kind,
    MapViewport viewport,
    Map<String, Object> parameters,
  ) async {
    final uri = baseUrl
        .resolve('/api/v1/stations/$path/')
        .replace(queryParameters: {'in_bbox': viewport.bbox, ...parameters});
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('Error al cargar el mapa (HTTP ${response.statusCode}).');
    }

    final body = _jsonObject(response.body);
    if (body['type'] != 'FeatureCollection' || body['features'] is! List) {
      throw const FormatException('La lista de puntos no es GeoJSON válido.');
    }
    return [
      for (final feature in body['features'] as List)
        _parseFeature(feature, kind),
    ];
  }

  @override
  Future<MapPlace?> getPlace(MapPlace place) => getById(place.id, place.kind);

  Future<MapPlace?> getById(String pointId, PlaceKind kind) async {
    final path = kind == PlaceKind.charger
        ? 'charging-points'
        : 'bike-stations';
    final id = Uri.encodeComponent(pointId);
    final uri = baseUrl.resolve('/api/v1/stations/$path/$id/');
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw Exception(
        'Error al cargar el punto (HTTP ${response.statusCode}).',
      );
    }
    return _parseFeature(_jsonObject(response.body), kind, detail: true);
  }

  MapPlace _parseFeature(Object? value, PlaceKind kind, {bool detail = false}) {
    if (value is! Map<String, dynamic> || value['type'] != 'Feature') {
      throw const FormatException('El punto no es GeoJSON válido.');
    }
    final properties = value['properties'];
    final geometry = value['geometry'];
    if (properties is! Map<String, dynamic> ||
        geometry is! Map<String, dynamic> ||
        geometry['type'] != 'Point' ||
        geometry['coordinates'] is! List) {
      throw const FormatException('Faltan propiedades o coordenadas.');
    }
    final coordinates = geometry['coordinates'] as List;
    if (coordinates.length < 2 ||
        coordinates[0] is! num ||
        coordinates[1] is! num) {
      throw const FormatException('Coordenadas no válidas.');
    }
    final longitude = (coordinates[0] as num).toDouble();
    final latitude = (coordinates[1] as num).toDouble();
    if (longitude < -180 ||
        longitude > 180 ||
        latitude < -90 ||
        latitude > 90) {
      throw const FormatException('Coordenadas fuera de rango.');
    }
    final id = properties['point_id'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Falta el identificador del punto.');
    }

    final isCharger = kind == PlaceKind.charger;
    final current = _string(properties['current_type']);
    final speed = _string(properties['speed_category']);
    final status = properties['status'];
    final operational = properties['operational'];
    final available = isCharger
        ? (status == 'OPEN'
              ? true
              : status == 'CLOSE'
              ? false
              : null)
        : operational is bool
        ? operational
        : null;

    String? summary;
    String? description;
    final details = <String>[];
    final sections = <PlaceInfoSection>[];

    if (isCharger) {
      final speedLabel = speed == null ? null : _speedLabel(speed);
      summary = [
        ?current,
        ?speedLabel,
        if (detail && properties['number_of_chargers'] is num)
          '${properties['number_of_chargers']} cargadores',
      ].join(' · ');
      if (summary.isEmpty) summary = null;
      if (detail) {
        final chargeFields = <String, String>{
          'Corriente': current ?? 'No disponible',
          'Velocidad': speedLabel ?? 'No disponible',
          'Cargadores':
              '${properties['number_of_chargers'] ?? 'No disponible'}',
          'Estado': available == null
              ? 'No disponible'
              : available
              ? 'Abierto'
              : 'Cerrado',
        };
        final chargerGroups =
            <
              ({
                String connector,
                String power,
                String schedule,
                _ChargerTariff tariff,
              }),
              int
            >{};
        final chargers = properties['chargers'];
        if (chargers is List) {
          for (final charger in chargers) {
            if (charger is! Map<String, dynamic>) continue;
            final chargerType = charger['charger_type'];
            final typeName = chargerType is Map<String, dynamic>
                ? _string(chargerType['name'])
                : null;
            final info = [
              typeName ?? 'Conector',
              if (charger['power'] is num) '${charger['power']} kW',
              if (charger['schedule'] is String) charger['schedule'] as String,
            ].join(' · ');
            final group = (
              connector: typeName ?? 'No disponible',
              power: charger['power'] is num
                  ? '${charger['power']} kW'
                  : 'No disponible',
              schedule: _string(charger['schedule']) ?? 'No disponible',
              tariff: _parseChargerTariff(charger),
            );
            if (!chargerGroups.containsKey(group)) {
              details.add(info);
              for (final field in _tariffFields(group.tariff).entries) {
                if (field.value != 'No disponible') {
                  details.add('${field.key}: ${field.value}');
                }
              }
            }
            chargerGroups.update(
              group,
              (count) => count + 1,
              ifAbsent: () => 1,
            );
          }
        }
        Map<String, String> groupFields(
          ({
            String connector,
            String power,
            String schedule,
            _ChargerTariff tariff,
          })
          group,
        ) => {
          'Conector': group.connector,
          'Potencia': group.power,
          'Horario': group.schedule,
          ..._tariffFields(group.tariff),
        };
        // Los cargadores iguales comparten ficha; los distintos conservan sus datos.
        if (chargerGroups.length == 1) {
          chargeFields.addAll(groupFields(chargerGroups.keys.single));
        }
        sections.add(PlaceInfoSection('Datos de carga', chargeFields));
        if (chargerGroups.length > 1) {
          for (final entry in chargerGroups.entries) {
            sections.add(
              PlaceInfoSection(
                '${entry.key.connector} · ${entry.value} ${entry.value == 1 ? 'cargador' : 'cargadores'}',
                groupFields(entry.key),
              ),
            );
          }
        }
      }
    } else {
      final system = _string(properties['system']);
      if (detail) {
        final electric = properties['available_electric_bikes'];
        final mechanical = properties['available_mechanical_bikes'];
        final slots = properties['available_slots'];
        summary = [
          if (electric is num) '$electric eléctricas',
          if (mechanical is num) '$mechanical mecánicas',
          if (slots is num) '$slots anclajes libres',
        ].join(' · ');
        if (summary.isEmpty) summary = null;
        sections.add(
          PlaceInfoSection('Datos de la estación', {
            'Bicicletas mecánicas': mechanical is num
                ? '$mechanical'
                : 'No disponible',
            'Bicicletas eléctricas': electric is num
                ? '$electric'
                : 'No disponible',
            'Anclajes disponibles': slots is num ? '$slots' : 'No disponible',
            'Capacidad': properties['capacity'] is num
                ? '${properties['capacity']} plazas'
                : 'No disponible',
            'Red': ?system,
            'Actualizado': ?_string(properties['last_updated']),
          }),
        );
        if (system != null) details.add('Red: $system');
        if (properties['capacity'] is num) {
          details.add('Capacidad: ${properties['capacity']} plazas');
        }
        if (properties['last_updated'] is String) {
          details.add('Actualizado: ${properties['last_updated']}');
        }
      } else {
        summary = system;
      }
      description = system == null ? null : 'Estación de $system';
    }

    final availabilityText = isCharger
        ? available == true
              ? 'Punto abierto'
              : available == false
              ? 'Punto cerrado'
              : null
        : available == true
        ? 'Estación operativa'
        : available == false
        ? 'Fuera de servicio'
        : null;

    return MapPlace(
      id: id,
      name:
          _string(properties['name']) ??
          (isCharger ? 'Punto de carga $id' : 'Estación de bicicletas $id'),
      address: _string(properties['address']),
      position: LatLng(latitude, longitude),
      kind: kind,
      available: available,
      bikeSystem: isCharger ? null : _string(properties['system']),
      availableBikes:
          !isCharger &&
              detail &&
              properties['available_electric_bikes'] is int &&
              properties['available_mechanical_bikes'] is int &&
              (properties['available_electric_bikes'] as int) >= 0 &&
              (properties['available_mechanical_bikes'] as int) >= 0
          ? (properties['available_electric_bikes'] as int) +
                (properties['available_mechanical_bikes'] as int)
          : null,
      availabilityText: availabilityText,
      summary: summary,
      description: description,
      details: details,
      infoSections: sections,
    );
  }

  _ChargerTariff _parseChargerTariff(Map<String, dynamic> charger) {
    final currency = _string(charger['currency'])?.toUpperCase();
    String? amount(String field) {
      final value = double.tryParse(charger[field]?.toString() ?? '');
      if (value == null || !value.isFinite || value < 0) return null;
      return currency == null ? '$value' : '$value $currency';
    }

    final perKwh = amount('price_per_kwh');
    final perMinute = amount('price_per_minute');
    final connectionFee = amount('connection_fee');
    final isFree = charger['is_free'] == true;
    final hasChargingPrice =
        perKwh != null || perMinute != null || connectionFee != null;
    final legacyPrice = charger['price'];
    final parkingGrace = charger['parking_grace_minutes'];

    return (
      price: isFree
          ? 'Recarga gratuita'
          : hasChargingPrice
          ? null
          : legacyPrice is num && legacyPrice.isFinite && legacyPrice > 0
          ? '$legacyPrice (unidad no indicada)'
          : 'No disponible',
      perKwh: isFree ? null : perKwh,
      perMinute: isFree ? null : perMinute,
      connectionFee: isFree ? null : connectionFee,
      parkingFee: amount('parking_fee_per_hour'),
      parkingGrace: parkingGrace is int && parkingGrace > 0
          ? '$parkingGrace min'
          : null,
    );
  }

  Map<String, String> _tariffFields(_ChargerTariff tariff) => {
    'Precio': ?tariff.price,
    'Precio por kWh': ?tariff.perKwh,
    'Precio por minuto': ?tariff.perMinute,
    'Coste de conexión': ?tariff.connectionFee,
    'Aparcamiento por hora': ?tariff.parkingFee,
    'Tiempo de cortesía': ?tariff.parkingGrace,
  };

  Map<String, dynamic> _jsonObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('La respuesta de la API no es un objeto.');
    }
    return decoded;
  }

  String? _string(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  String _speedLabel(String speed) => switch (speed) {
    'Fast' => 'Rápido',
    'Semi-fast' => 'Semirrápido',
    'Super-fast' => 'Ultrarrápido',
    _ => speed,
  };
}
