import 'package:latlong2/latlong.dart';

import '../models/bike_suitability.dart';

abstract interface class BikeWeather {
  Future<BikeSuitability> getSuitability(LatLng position);
}
