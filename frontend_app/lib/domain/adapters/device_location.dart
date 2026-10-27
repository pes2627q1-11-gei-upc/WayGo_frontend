import 'package:latlong2/latlong.dart';

abstract interface class DeviceLocation {
  Future<LatLng> currentPosition();
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.message);

  final String message;
}
