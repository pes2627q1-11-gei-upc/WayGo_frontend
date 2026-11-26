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
    this.bikeSystem,
    this.availableBikes,
    this.availabilityText,
    this.summary,
    this.description,
    this.details = const [],
    this.infoSections = const [],
  });

  final String id;
  final String name;
  final String? address;
  final LatLng position;
  final PlaceKind kind;
  final bool? available;
  final String? bikeSystem;
  // Null si no se conoce el recuento completo del detalle.
  final int? availableBikes;

  bool get canRequestAvailability =>
      kind == PlaceKind.bikeStation &&
      const ['bicing', 'ambici'].contains(bikeSystem?.toLowerCase()) &&
      availableBikes == 0;
  final String? availabilityText;
  final String? summary;
  final String? description;
  final List<String> details;
  final List<PlaceInfoSection> infoSections;
}

Uri googleMapsDirectionsUri(MapPlace place) =>
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${place.position.latitude},${place.position.longitude}',
    });

// Datos de presentación etiquetados; la UI no necesita interpretar texto de la API.
class PlaceInfoSection {
  const PlaceInfoSection(this.title, this.fields);
  final String title;
  final Map<String, String> fields;
}
