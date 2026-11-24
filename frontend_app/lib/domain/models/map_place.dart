import 'package:latlong2/latlong.dart';

enum PlaceKind { charger, bikeStation }

class MapPlace {
  const MapPlace({
    required this.id,
    required this.name,
    this.address,
    required this.position,
    required this.kind,
    this.currentType,
    this.speedCategory,
    this.available,
    this.hasAvailableBikes = false,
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
  final String? currentType;
  final String? speedCategory;
  final bool? available;
  final bool hasAvailableBikes;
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

  bool get hasAvailability {
    if (kind == PlaceKind.charger) {
      return available == true;
    }
    return hasAvailableBikes;
  }

  bool get isFastDc {
    final hasDc = currentType == 'DC' || currentType == 'AC/DC';
    final isFast = speedCategory == 'Fast' || speedCategory == 'Super-fast';
    return kind == PlaceKind.charger && hasDc && isFast;
  }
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
