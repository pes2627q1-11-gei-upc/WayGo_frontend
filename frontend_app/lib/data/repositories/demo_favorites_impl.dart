import 'package:latlong2/latlong.dart';

import '../../domain/adapters/favorites.dart';
import '../../domain/models/map_place.dart';

class DemoFavoritesImpl implements Favorites {
  DemoFavoritesImpl({List<MapPlace> initial = favoriteDemoPlaces})
    : _places = {for (final place in initial) favoriteKey(place): place};
  static final shared = DemoFavoritesImpl();
  final Map<String, MapPlace> _places;
  @override
  Future<List<MapPlace>> list() async => List.unmodifiable(_places.values);
  @override
  Future<void> save(MapPlace place) async =>
      _places[favoriteKey(place)] = place;
  @override
  Future<void> remove(MapPlace place) async =>
      _places.remove(favoriteKey(place));
}

// Ejemplos ficticios. No representan disponibilidad real ni favoritos del usuario.
const favoriteDemoPlaces = [
  MapPlace(
    id: 'demo-fav-eixample',
    name: 'Punto de carga · Eixample',
    address: 'Carrer de Mallorca, 401 · Barcelona',
    position: LatLng(41.4036, 2.1755),
    kind: PlaceKind.charger,
    available: true,
    availabilityText: '3 de 6 libres',
    summary: 'CCS2 · 150 kW',
    infoSections: [
      PlaceInfoSection('Datos de carga', {
        'Conector': 'CCS2',
        'Potencia': '150 kW',
        'Disponibilidad': '3 de 6 libres',
        'Horario': '24 horas',
      }),
    ],
  ),
  MapPlace(
    id: 'demo-fav-sants',
    name: 'Electra Sants Estació',
    address: 'Carrer de Viriat, 39 · Barcelona',
    position: LatLng(41.3809, 2.1400),
    kind: PlaceKind.charger,
    available: false,
    availabilityText: 'Sin plazas libres',
    summary: 'CCS2 · 120 kW',
    infoSections: [
      PlaceInfoSection('Datos de carga', {
        'Conector': 'CCS2',
        'Potencia': '120 kW',
        'Disponibilidad': 'Sin plazas libres',
        'Horario': '24 horas',
      }),
    ],
  ),
  MapPlace(
    id: 'demo-fav-bicing',
    name: 'Estación de bicicletas · Poblenou',
    address: 'Carrer del Doctor Trueta, 222 · Barcelona',
    position: LatLng(41.3996, 2.2027),
    kind: PlaceKind.bikeStation,
    available: true,
    availabilityText: '12 bicicletas disponibles',
    summary: '8 mecánicas · 4 eléctricas',
    infoSections: [
      PlaceInfoSection('Datos de la estación', {
        'Bicicletas mecánicas': '8',
        'Bicicletas eléctricas': '4',
        'Anclajes disponibles': '8',
        'Capacidad': '20 plazas',
      }),
    ],
  ),
];
