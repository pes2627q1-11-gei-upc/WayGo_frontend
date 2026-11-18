import 'package:flutter/foundation.dart';

import '../../domain/adapters/vehicles.dart';
import '../../domain/models/vehicle.dart';
import '../../domain/models/license_plate.dart';

class VehiclesBloc extends ChangeNotifier {
  VehiclesBloc(this.source);
  final Vehicles source;
  List<Vehicle> vehicles = [];
  bool loading = false;
  bool busy = false;
  String? error;
  bool _disposed = false;
  Vehicle? get activeVehicle {
    for (final vehicle in vehicles) {
      if (vehicle.active) return vehicle;
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String _message(Object error) => error is VehiclesException
      ? error.message
      : 'No se pudieron cargar los vehículos. Inténtalo de nuevo.';

  Future<void> load() async {
    if (loading || busy) return;
    loading = true;
    error = null;
    _notify();
    try {
      vehicles = await source.list();
    } catch (e) {
      error = _message(e);
    } finally {
      loading = false;
      _notify();
    }
  }

  // Tras cada cambio consultamos la lista: el servidor decide el vehículo activo.
  Future<bool> _change(Future<void> Function() action) async {
    if (busy || loading) return false;
    busy = true;
    error = null;
    _notify();
    var changed = false;
    try {
      await action();
      changed = true;
      vehicles = await source.list();
    } catch (e) {
      error = changed
          ? 'Cambio guardado, pero no se pudo actualizar la lista. Pulsa Reintentar.'
          : _message(e);
    } finally {
      busy = false;
      _notify();
    }
    return changed;
  }

  Future<bool> register(
    String plate,
    String brand,
    String model, {
    VehicleSpecs specs = const VehicleSpecs(),
  }) => _change(() async {
    final validationError = validateLicensePlate(plate);
    if (validationError != null) throw VehiclesException(validationError);
    final specsError = specs.validate();
    if (specsError != null) throw VehiclesException(specsError);
    await source.register(
      licensePlate: normalizeLicensePlate(plate),
      brand: brand,
      model: model,
      specs: specs,
    );
  });
  Future<bool> select(Vehicle vehicle) => _change(() async {
    await source.select(vehicle.licensePlate);
  });
  Future<bool> delete(Vehicle vehicle) =>
      _change(() => source.delete(vehicle.licensePlate));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
