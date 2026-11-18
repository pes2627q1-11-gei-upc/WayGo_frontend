import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_vehicles_impl.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/adapters/vehicles.dart';
import 'package:waygo/domain/models/vehicle.dart';
import 'package:waygo/domain/models/license_plate.dart';
import 'package:waygo/ui/controllers/vehicles_bloc.dart';
import 'package:waygo/ui/screens/vehicles_screen.dart';
import 'package:waygo/ui/widgets/vehicles/vehicle_card.dart';

const first = Vehicle(
  licensePlate: '1234 BCD',
  brand: 'Tesla',
  model: 'Model 3',
  active: true,
);
const second = Vehicle(
  licensePlate: '8888 XYZ',
  brand: 'BYD',
  model: 'Dolphin',
  active: false,
);

class FakeVehicles implements Vehicles {
  List<Vehicle> rows = [first, second];
  int requests = 0;
  bool fail = false;
  Completer<void>? pending;
  @override
  Future<List<Vehicle>> list() async {
    requests++;
    if (fail) throw const VehiclesException('Sin conexión');
    return rows;
  }

  @override
  Future<List<VehicleMake>> catalog() async => [
    const VehicleMake(name: 'Tesla', models: ['Model 3', 'Model Y']),
    const VehicleMake(name: 'BMW', models: ['i4']),
  ];
  @override
  Future<Vehicle> register({
    required String licensePlate,
    required String brand,
    required String model,
    VehicleSpecs specs = const VehicleSpecs(),
  }) async {
    final car = Vehicle(
      licensePlate: licensePlate,
      brand: brand,
      model: model,
      active: rows.isEmpty,
      specs: specs,
    );
    rows = [...rows, car];
    return car;
  }

  @override
  Future<Vehicle> select(String plate) async {
    await pending?.future;
    rows = rows
        .map(
          (car) => Vehicle(
            licensePlate: car.licensePlate,
            brand: car.brand,
            model: car.model,
            active: car.licensePlate == plate,
            specs: car.specs,
            imageUrl: car.imageUrl,
          ),
        )
        .toList();
    return rows.firstWhere((car) => car.active);
  }

  @override
  Future<void> delete(String plate) async {
    rows = rows.where((car) => car.licensePlate != plate).toList();
    if (rows.isNotEmpty) await select(rows.first.licensePlate);
  }
}

void main() {
  test('lee los nuevos campos técnicos como decimales o números y admite datos ausentes', () {
    final car = Vehicle.fromJson({
      'license_plate': '1234 BCD',
      'brand': 'BMW',
      'model': 'i4',
      'active': true,
      'image_url': 'https://example.com/bmw.png',
      'charger_types': ['type_2', 'ccs_combo_2'],
      'max_ac_power_kw': '11.00',
      'max_dc_power_kw': 205,
      'battery_capacity_kwh': '81.30',
    });
    expect(car.imageUrl, 'https://example.com/bmw.png');
    expect(car.specs.maxAcPowerKw, 11);
    expect(car.specs.maxDcPowerKw, 205);
    expect(
      formatVehicleQuantity(car.specs.batteryCapacityKwh, 'kWh'),
      '81,3 kWh',
    );
    expect(formatVehicleQuantity(null, 'kW'), 'No disponible');
    expect(formatVehicleQuantity(0, 'kW'), '0 kW');
    expect(
      const VehicleSpecs(chargerTypes: ['type_2', 'type_2']).validate(),
      isNotNull,
    );
    expect(const VehicleSpecs(maxAcPowerKw: -1).validate(), isNotNull);
  });

  test('exige todos los datos técnicos y permite cero según la API', () {
    const valid = VehicleSpecs(
      chargerTypes: ['type_2'],
      maxAcPowerKw: 11,
      maxDcPowerKw: 0,
      batteryCapacityKwh: 60,
    );
    expect(valid.validate(), isNull);
    for (final specs in [
      const VehicleSpecs(),
      const VehicleSpecs(
        maxAcPowerKw: 11,
        maxDcPowerKw: 0,
        batteryCapacityKwh: 60,
      ),
      const VehicleSpecs(
        chargerTypes: ['type_2'],
        maxDcPowerKw: 0,
        batteryCapacityKwh: 60,
      ),
      const VehicleSpecs(
        chargerTypes: ['type_2'],
        maxAcPowerKw: 11,
        batteryCapacityKwh: 60,
      ),
      const VehicleSpecs(
        chargerTypes: ['type_2'],
        maxAcPowerKw: 11,
        maxDcPowerKw: 0,
      ),
      const VehicleSpecs(
        chargerTypes: ['type_2'],
        maxAcPowerKw: -1,
        maxDcPowerKw: 0,
        batteryCapacityKwh: 60,
      ),
      const VehicleSpecs(
        chargerTypes: ['type_2'],
        maxAcPowerKw: 11.123,
        maxDcPowerKw: 0,
        batteryCapacityKwh: 60,
      ),
    ]) {
      expect(specs.validate(), isNotNull);
    }
  });

  test('no envía registros sin datos técnicos obligatorios', () async {
    var sent = false;
    final source = ApiVehiclesImpl(
      baseUrl: Uri.parse('http://localhost'),
      accessToken: 'test',
      sessionStore: SessionStore(),
      client: MockClient((request) async {
        sent = true;
        return http.Response('{}', 201);
      }),
    );
    await expectLater(
      source.register(licensePlate: '1234 BCD', brand: 'BMW', model: 'i4'),
      throwsA(isA<VehiclesException>()),
    );
    expect(sent, false);
    source.dispose();
  });

  testWidgets(
    'la tarjeta despliega las especificaciones sin datos inventados',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VehicleCard(
              vehicle: const Vehicle(
                licensePlate: '1234 BCD',
                brand: 'BMW',
                model: 'i4',
                active: true,
                specs: VehicleSpecs(
                  chargerTypes: ['type_2', 'ccs_combo_2'],
                  maxAcPowerKw: 11,
                  maxDcPowerKw: 205,
                  batteryCapacityKwh: 81.3,
                ),
              ),
              expanded: true,
              busy: false,
              onToggle: () {},
              onSelect: () {},
              onDelete: () {},
            ),
          ),
        ),
      );
      expect(find.text('Tipo 2 · CCS Combo 2'), findsOneWidget);
      expect(find.text('11 kW'), findsOneWidget);
      expect(find.text('205 kW'), findsOneWidget);
      expect(find.text('81,3 kWh'), findsOneWidget);
      expect(find.text('Activo'), findsOneWidget);
    },
  );

  test('solo admite cuatro números y tres consonantes válidas', () {
    for (final plate in [
      '1234 BCD',
      '0000BBB',
      '9999 ZZZ',
      ' 1234 bcd ',
      '1234   BCD',
    ]) {
      expect(validateLicensePlate(plate), isNull, reason: plate);
      expect(
        normalizeLicensePlate(plate),
        matches(r'^[0-9]{4} [BCDFGHJKLMNPRSTVWXYZ]{3}$'),
      );
    }
    for (final plate in [
      '',
      'asjfdaihfhbaifsaif',
      '123BCD',
      '12345BCD',
      '1234AB',
      '1234BCDF',
      '1234 ABC',
      '1234 BQD',
      '1234 BÑD',
      '1234 BÉD',
      'AB-123-CD',
      'AB12 CDE',
      '1234-BCD',
      '12 34 BCD',
      '１２３４BCD',
    ]) {
      expect(validateLicensePlate(plate), isNotNull, reason: plate);
    }
  });

  test('no envía matrículas incorrectas a la API', () async {
    var sent = false;
    final source = ApiVehiclesImpl(
      baseUrl: Uri.parse('http://localhost'),
      accessToken: 'test',
      sessionStore: SessionStore(),
      client: MockClient((request) async {
        sent = true;
        return http.Response('{}', 201);
      }),
    );
    await expectLater(
      source.register(
        licensePlate: 'textoaleatorio',
        brand: 'BMW',
        model: 'i4',
      ),
      throwsA(isA<VehiclesException>()),
    );
    expect(sent, false);
    source.dispose();
  });

  test(
    'la API envía matrícula normalizada, autenticación y lee el catálogo real',
    () async {
      final requests = <http.Request>[];
      final source = ApiVehiclesImpl(
        baseUrl: Uri.parse('http://localhost'),
        accessToken: 'test-token',
        sessionStore: SessionStore(),
        client: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('makes/')) {
            return http.Response(
              jsonEncode({
                'makes': [
                  {
                    'name': 'Tesla',
                    'models': ['Model 3'],
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'license_plate': '1234 BCD',
              'brand': 'Tesla',
              'model': 'Model 3',
              'active': true,
              'image_url': null,
            }),
            201,
          );
        }),
      );
      expect((await source.catalog()).single.models, ['Model 3']);
      expect(
        (await source.register(
          licensePlate: ' 1234 bcd ',
          brand: 'Tesla',
          model: 'Model 3',
          specs: const VehicleSpecs(
            chargerTypes: ['type_2', 'ccs_combo_2'],
            maxAcPowerKw: 11,
            maxDcPowerKw: 170,
            batteryCapacityKwh: 60.5,
          ),
        )).active,
        true,
      );
      expect(requests.last.headers['Authorization'], 'Bearer test-token');
      expect(jsonDecode(requests.last.body)['license_plate'], '1234 BCD');
      expect(jsonDecode(requests.last.body)['charger_types'], [
        'type_2',
        'ccs_combo_2',
      ]);
      expect(jsonDecode(requests.last.body)['battery_capacity_kwh'], 60.5);
      source.dispose();
    },
  );

  test(
    'seleccionar bloquea envíos duplicados y respeta el activo del servidor',
    () async {
      final source = FakeVehicles();
      final bloc = VehiclesBloc(source);
      await bloc.load();
      source.pending = Completer<void>();
      final changing = bloc.select(second);
      expect(bloc.busy, true);
      expect(await bloc.select(first), false);
      source.pending!.complete();
      expect(await changing, true);
      expect(bloc.activeVehicle?.licensePlate, second.licensePlate);
      source.pending = null;
      expect(await bloc.delete(second), true);
      expect(bloc.activeVehicle?.licensePlate, first.licensePlate);
      source.fail = true;
      await bloc.load();
      expect(bloc.vehicles.single.licensePlate, first.licensePlate);
      expect(bloc.error, 'Sin conexión');
      bloc.dispose();
    },
  );

  testWidgets(
    'permite seleccionar, cancelar el borrado y registrar desde el catálogo',
    (tester) async {
      final source = FakeVehicles();
      await tester.pumpWidget(
        MaterialApp(
          home: VehiclesScreen(
            baseUrl: Uri.parse('http://localhost'),
            vehiclesSource: source,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('BYD Dolphin'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Seleccionar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seleccionar'));
      await tester.pumpAndSettle();
      expect(source.rows.last.active, true);
      await tester.ensureVisible(find.byTooltip('Eliminar vehículo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Eliminar vehículo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(source.rows.length, 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Añadir vehículo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      expect(find.text('Selecciona una marca.'), findsOneWidget);
      expect(find.text('Selecciona al menos un conector.'), findsOneWidget);
      expect(find.text('Completa este campo.'), findsNWidgets(3));
      await tester.ensureVisible(find.byKey(const ValueKey('catalog-Marca')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('catalog-Marca')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('catalog-search')),
        'zzzzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No hay coincidencias en el catálogo.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('catalog-search')),
        'tes',
      );
      await tester.pumpAndSettle();
      expect(find.text('BMW'), findsNothing);
      await tester.tap(find.text('Tesla').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('catalog-Modelo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('catalog-Modelo')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('catalog-search')), '3');
      await tester.pumpAndSettle();
      expect(find.text('Model Y'), findsNothing);
      await tester.tap(find.text('Model 3').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('catalog-Marca')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('catalog-Marca')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BMW').last);
      await tester.pumpAndSettle();
      expect(find.text('Model 3'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('catalog-Modelo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('catalog-Modelo')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('i4').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('vehicle-plate')),
        '???',
      );
      await tester.ensureVisible(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Introduce 4 números y 3 consonantes, sin Ñ ni Q. Ej.: 1234 BCD.',
        ),
        findsOneWidget,
      );
      expect(source.rows.length, 2);
      await tester.enterText(
        find.byKey(const ValueKey('vehicle-plate')),
        '  4321 bcd  ',
      );
      await tester.ensureVisible(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tipo 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tipo 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CCS Combo 2'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('vehicle-ac')), '-1');
      await tester.ensureVisible(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      expect(source.rows.length, 2);
      expect(
        find.text('Valor entre 0 y 99999,99 (máx. 2 decimales).'),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(const ValueKey('vehicle-ac')), '11');
      await tester.enterText(find.byKey(const ValueKey('vehicle-dc')), '205');
      await tester.enterText(
        find.byKey(const ValueKey('vehicle-battery')),
        '81,3',
      );
      await tester.ensureVisible(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar vehículo'));
      await tester.pumpAndSettle();
      expect(source.rows.last.licensePlate, '4321 BCD');
      expect(source.rows.last.specs.maxAcPowerKw, 11);
      expect(source.rows.last.specs.batteryCapacityKwh, 81.3);
      expect(source.rows.last.specs.chargerTypes, ['type_2', 'ccs_combo_2']);
      expect(source.rows.last.brand, 'BMW');
      expect(source.rows.last.model, 'i4');
      expect(find.text('Guardar vehículo'), findsNothing);
    },
  );

  testWidgets('un invitado no consulta vehículos ni puede registrar', (
    tester,
  ) async {
    final source = FakeVehicles();
    await tester.pumpWidget(
      MaterialApp(
        home: VehiclesScreen(
          baseUrl: Uri.parse('http://localhost'),
          isGuest: true,
          vehiclesSource: source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(source.requests, 0);
    expect(find.text('Guardar vehículo'), findsNothing);
    expect(find.textContaining('cuenta registrada'), findsOneWidget);
  });
}
