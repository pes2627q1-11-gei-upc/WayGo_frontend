class Vehicle {
  const Vehicle({
    required this.licensePlate,
    required this.brand,
    required this.model,
    required this.active,
    this.imageUrl,
    this.specs = const VehicleSpecs(),
  });
  final String licensePlate;
  final String brand;
  final String model;
  final bool active;
  final String? imageUrl;
  final VehicleSpecs specs;
  String get name => '$brand $model';

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    if (json['license_plate'] is! String ||
        json['brand'] is! String ||
        json['model'] is! String ||
        json['active'] is! bool) {
      throw const FormatException('Respuesta de vehículo no válida.');
    }
    return Vehicle(
      licensePlate: json['license_plate'],
      brand: json['brand'],
      model: json['model'],
      active: json['active'],
      imageUrl: json['image_url'] as String?,
      specs: VehicleSpecs.fromJson(json),
    );
  }
}

class VehicleMake {
  const VehicleMake({required this.name, required this.models});
  final String name;
  final List<String> models;
}

class VehiclesException implements Exception {
  const VehiclesException(this.message);
  final String message;
  @override
  String toString() => message;
}

const vehicleChargerTypes = <String, String>{
  'type_1': 'Tipo 1',
  'type_2': 'Tipo 2',
  'schuko': 'Schuko',
  'ccs_combo_1': 'CCS Combo 1',
  'ccs_combo_2': 'CCS Combo 2',
  'chademo': 'CHAdeMO',
  'nacs': 'NACS',
  'gb_t': 'GB/T',
};

class VehicleSpecs {
  const VehicleSpecs({
    this.chargerTypes = const [],
    this.maxAcPowerKw,
    this.maxDcPowerKw,
    this.batteryCapacityKwh,
  });
  final List<String> chargerTypes;
  final double? maxAcPowerKw;
  final double? maxDcPowerKw;
  final double? batteryCapacityKwh;

  bool get supportsAc {
    return (maxAcPowerKw ?? 0) > 0;
  }

  bool get supportsDc {
    return (maxDcPowerKw ?? 0) > 0;
  }

  factory VehicleSpecs.fromJson(Map<String, dynamic> json) => VehicleSpecs(
    chargerTypes: List<String>.from(json['charger_types'] as List? ?? []),
    // Django puede serializar los decimales como cadenas.
    maxAcPowerKw: double.tryParse('${json['max_ac_power_kw']}'),
    maxDcPowerKw: double.tryParse('${json['max_dc_power_kw']}'),
    batteryCapacityKwh: double.tryParse('${json['battery_capacity_kwh']}'),
  );

  Map<String, dynamic> toJson() => {
    'charger_types': chargerTypes,
    if (maxAcPowerKw != null) 'max_ac_power_kw': maxAcPowerKw,
    if (maxDcPowerKw != null) 'max_dc_power_kw': maxDcPowerKw,
    if (batteryCapacityKwh != null) 'battery_capacity_kwh': batteryCapacityKwh,
  };

  String? validate() {
    if (chargerTypes.isEmpty ||
        chargerTypes.length > 2 ||
        chargerTypes.toSet().length != chargerTypes.length ||
        chargerTypes.any((type) => !vehicleChargerTypes.containsKey(type))) {
      return 'Selecciona uno o dos conectores diferentes.';
    }
    for (final value in [maxAcPowerKw, maxDcPowerKw, batteryCapacityKwh]) {
      if (value == null) {
        return 'Completa las potencias AC y DC y la capacidad de batería.';
      }
      if (!value.isFinite ||
          value < 0 ||
          value > 99999.99 ||
          (value * 100 - (value * 100).round()).abs() > 0.000001) {
        return 'Introduce valores entre 0 y 99999,99 con hasta dos decimales.';
      }
    }
    return null;
  }
}

String formatVehicleQuantity(double? value, String unit) {
  // Cero es un valor válido; solo los datos ausentes quedan sin informar.
  if (value == null || !value.isFinite || value < 0) return 'No disponible';
  return '${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',')} $unit';
}
