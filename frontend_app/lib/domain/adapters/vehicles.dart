import '../models/vehicle.dart';

abstract interface class Vehicles {
  Future<List<Vehicle>> list();
  Future<List<VehicleMake>> catalog();
  Future<Vehicle> register({
    required String licensePlate,
    required String brand,
    required String model,
    VehicleSpecs specs = const VehicleSpecs(),
  });
  Future<Vehicle> select(String licensePlate);
  Future<void> delete(String licensePlate);
}
