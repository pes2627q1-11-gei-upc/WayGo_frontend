import 'package:latlong2/latlong.dart';

enum PlaceKind { charger, bikeStation }

// Datos locales para construir la pantalla antes de conectar las fuentes reales.
class MapPlace {
  const MapPlace({
    required this.id,
    required this.name,
    required this.address,
    required this.position,
    required this.kind,
    required this.available,
    required this.summary,
    required this.description,
  });

  final String id;
  final String name;
  final String address;
  final LatLng position;
  final PlaceKind kind;
  final bool available;
  final String summary;
  final String description;
}

// Las coordenadas y la disponibilidad son ilustrativas, no estaciones reales.
const demoPlaces = <MapPlace>[
  MapPlace(
    id: 'mallorca',
    name: 'Punto de carga · Mallorca',
    address: 'Zona de la Sagrada Família, Barcelona',
    position: LatLng(41.4036, 2.1755),
    kind: PlaceKind.charger,
    available: true,
    summary: 'CCS2 · 150 kW · 3 plazas libres',
    description:
        'Carga rápida de demostración. Conector CCS2 y tres plazas de ejemplo.',
  ),
  MapPlace(
    id: 'gracia',
    name: 'Punto de carga · Gràcia',
    address: 'Zona de Gràcia, Barcelona',
    position: LatLng(41.4018, 2.1559),
    kind: PlaceKind.charger,
    available: true,
    summary: 'Tipo 2 · 22 kW · 1 plaza libre',
    description: 'Carga convencional de demostración. La disponibilidad no se actualiza en tiempo real.',
  ),
  MapPlace(
    id: 'marina',
    name: 'Punto de carga · Marina',
    address: 'Zona de la Marina, Barcelona',
    position: LatLng(41.3970, 2.1890),
    kind: PlaceKind.charger,
    available: false,
    summary: 'CCS2 · 100 kW · Sin plazas libres',
    description:
        'Cargador rápido de demostración. El estado ocupado es ficticio.',
  ),
  MapPlace(
    id: 'eixample',
    name: 'Estación de bicicletas · Eixample',
    address: 'Zona del Eixample, Barcelona',
    position: LatLng(41.3916, 2.1664),
    kind: PlaceKind.bikeStation,
    available: true,
    summary: '8 bicicletas · 4 eléctricas',
    description: 'Estación de ejemplo con bicicletas mecánicas y eléctricas.',
  ),
  MapPlace(
    id: 'poblenou',
    name: 'Estación de bicicletas · Poblenou',
    address: 'Zona del Poblenou, Barcelona',
    position: LatLng(41.3996, 2.2027),
    kind: PlaceKind.bikeStation,
    available: false,
    summary: 'Sin bicicletas · 12 anclajes libres',
    description: 'Estación de ejemplo sin bicicletas disponibles en este momento ficticio.',
  ),
  MapPlace(
    id: 'sant_antoni',
    name: 'Estación de bicicletas · Sant Antoni',
    address: 'Zona de Sant Antoni, Barcelona',
    position: LatLng(41.3789, 2.1620),
    kind: PlaceKind.bikeStation,
    available: true,
    summary: '6 bicicletas eléctricas · 9 anclajes',
    description: 'Estación de bicicletas de demostración cerca de Sant Antoni.',
  ),
];

Uri googleMapsDirectionsUri(MapPlace place) =>
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${place.position.latitude},${place.position.longitude}',
    });
