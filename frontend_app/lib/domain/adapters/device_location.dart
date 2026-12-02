import 'package:latlong2/latlong.dart';

abstract interface class DeviceLocation {
  Future<LatLng> currentPosition();
  Future<bool> openLocationSettings();
}

class DeviceLocationDisabledException implements Exception {
  const DeviceLocationDisabledException();
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.message);

  final String message;
}
