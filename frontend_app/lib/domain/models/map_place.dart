import 'package:latlong2/latlong.dart';

enum PlaceKind { charger, bikeStation }

class MapPlace {
  const MapPlace({
    required this.id,
    required this.name,
    this.address,
    required this.position,
    required this.kind,
    this.available,
    this.availabilityText,
    this.summary,
    this.description,
    this.details = const [],
  });

  final String id;
  final String name;
  final String? address;
  final LatLng position;
  final PlaceKind kind;
  final bool? available;
  final String? availabilityText;
  final String? summary;
  final String? description;
  final List<String> details;
}

Uri googleMapsDirectionsUri(MapPlace place) =>
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${place.position.latitude},${place.position.longitude}',
    });
