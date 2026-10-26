import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../map_place.dart';

const _darkGreen = Color(0xFF174C3A);
const _brightGreen = Color(0xFF47AC3A);
const _softGreen = Color(0xFFEAF4E8);

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.accessToken});

  final String? accessToken;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapPlace? _selectedPlace;

  Future<void> _openDirections(MapPlace place) async {
    // Google Maps se ocupa de calcular la ruta; WayGo solo envía el destino.
    try {
      final opened = await launchUrl(
        googleMapsDirectionsUri(place),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _showRouteError();
    } catch (_) {
      if (mounted) _showRouteError();
    }
  }

  void _showRouteError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo abrir Google Maps.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            _searchAndFilters(),
            _quickFilters(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Positioned.fill(child: _map()),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: _mapLabel(
                        '${demoPlaces.length} puntos · Datos de demostración',
                      ),
                    ),
                    Positioned(
                      top: 48,
                      right: 10,
                      child: _mapLabel('© OpenStreetMap contributors'),
                    ),
                    if (_selectedPlace != null)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: constraints.maxHeight * 0.65,
                          ),
                          child: SingleChildScrollView(
                            child: _placeCard(_selectedPlace!),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        height: 72,
        backgroundColor: Colors.white,
        indicatorColor: _softGreen,
        onDestinationSelected: (_) {}, // Secciones para una fase posterior.
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Mapa'),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            label: 'Vehículos',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            label: 'Preferidos',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 12, 4),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: _softGreen,
          child: Icon(Icons.directions_car_outlined, color: _darkGreen),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mi vehículo',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              Text(
                'Tesla Model 3',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _darkGreen,
                ),
              ),
            ],
          ),
        ),
        const Chip(
          label: Text('CCS2', style: TextStyle(fontSize: 11)),
          backgroundColor: _softGreen,
          side: BorderSide.none,
          visualDensity: VisualDensity.compact,
        ),
        IconButton(
          tooltip: 'Notificaciones (pendiente)',
          icon: const Icon(Icons.notifications_none, color: _darkGreen),
          onPressed: () {},
        ),
      ],
    ),
  );

  Widget _searchAndFilters() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
    child: Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE0E6DF)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.search, color: _brightGreen),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Buscar estaciones o direcciones',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.black45, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: 'Filtros (pendiente)',
          onPressed: () {},
          icon: const Icon(Icons.tune),
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: Colors.white,
            foregroundColor: _darkGreen,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFE0E6DF)),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _quickFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Row(
      children: [
        _filterChip('Cargadores', Icons.electric_bolt),
        _filterChip('Bicicletas', Icons.pedal_bike),
        _filterChip('Disponibles', Icons.check_circle_outline),
        _filterChip('DC Rápido', Icons.bolt),
      ],
    ),
  );

  Widget _filterChip(String label, IconData icon) => Padding(
    padding: const EdgeInsets.only(right: 7),
    child: ActionChip(
      avatar: Icon(icon, size: 16, color: _darkGreen),
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onPressed: () {}, // El filtrado llegará cuando existan datos reales.
      backgroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFFE0E6DF)),
    ),
  );

  Widget _map() => FlutterMap(
    options: MapOptions(
      initialCenter: const LatLng(41.3947, 2.1770),
      initialZoom: 13,
      minZoom: 11,
      maxZoom: 18,
      onTap: (_, _) => setState(() => _selectedPlace = null),
    ),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.example.waygo',
      ),
      MarkerLayer(
        markers: [
          for (final place in demoPlaces)
            Marker(
              point: place.position,
              width: 52,
              height: 52,
              child: _marker(place),
            ),
        ],
      ),
    ],
  );

  Widget _marker(MapPlace place) {
    final selected = _selectedPlace?.id == place.id;
    final isBike = place.kind == PlaceKind.bikeStation;
    final background = selected
        ? _darkGreen
        : isBike
        ? _brightGreen
        : Colors.white;
    return Tooltip(
      message: place.name,
      child: Material(
        color: background,
        elevation: 4,
        shape: const CircleBorder(),
        child: InkWell(
          key: ValueKey('marker-${place.id}'),
          customBorder: const CircleBorder(),
          onTap: () => setState(() => _selectedPlace = place),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                isBike ? Icons.pedal_bike : Icons.electric_bolt,
                color: selected || isBike ? Colors.white : _darkGreen,
                size: 26,
              ),
              if (!place.available)
                const Positioned(
                  right: 3,
                  bottom: 3,
                  child: Icon(
                    Icons.remove_circle,
                    size: 14,
                    color: Color(0xFFB45345),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mapLabel(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: const TextStyle(fontSize: 10, color: _darkGreen)),
  );

  Widget _placeCard(MapPlace place) => Container(
    key: const ValueKey('place-card'),
    padding: const EdgeInsets.fromLTRB(16, 8, 12, 14),
    decoration: BoxDecoration(
      color: _darkGreen,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 3,
            margin: const EdgeInsets.only(bottom: 5),
            decoration: BoxDecoration(
              color: Colors.white54,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                place.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Cerrar información',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _selectedPlace = null),
              icon: const Icon(Icons.close, size: 18, color: Colors.white),
            ),
          ],
        ),
        Text(
          place.address,
          style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 12),
        ),
        const SizedBox(height: 9),
        Text(
          place.available
              ? 'Disponible · ${place.summary}'
              : 'No disponible · ${place.summary}',
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        const SizedBox(height: 5),
        const Text(
          'Datos y ubicación de demostración',
          style: TextStyle(color: Color(0xFFDCE9DF), fontSize: 11),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => _openDirections(place),
                style: FilledButton.styleFrom(backgroundColor: _brightGreen),
                child: const Text(
                  'Cómo llegar',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _showDetails(place),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFA4C5AD)),
                ),
                child: const Text(
                  'Ver detalles',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  void _showDetails(MapPlace place) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              place.name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: _darkGreen,
              ),
            ),
            const SizedBox(height: 8),
            Text(place.address),
            const SizedBox(height: 12),
            Text(place.summary),
            const SizedBox(height: 12),
            Text(place.description),
            const SizedBox(height: 16),
            const Text(
              'Información y posición ficticias para probar la interfaz.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}
