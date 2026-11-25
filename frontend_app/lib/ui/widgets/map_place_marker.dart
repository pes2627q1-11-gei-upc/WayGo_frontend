import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/models/map_place.dart';
import 'map_widgets.dart';

class MapPlaceMarker extends StatelessWidget {
  const MapPlaceMarker({
    super.key,
    required this.places,
    required this.selectedPlace,
    required this.currentLocation,
    required this.onPlaceTap,
    required this.onClusterTap,
  });

  static const clusterRadius = 28.0;

  final List<MapPlace> places;
  final MapPlace? selectedPlace;
  final LatLng? currentLocation;
  final ValueChanged<MapPlace> onPlaceTap;
  final void Function(List<MapPlace> places, LatLngBounds bounds) onClusterTap;

  @override
  Widget build(BuildContext context) {
    final groups = groupVisiblePlaces(MapCamera.of(context));
    return MarkerLayer(
      markers: [
        if (currentLocation case final location?)
          Marker(
            point: location,
            width: 28,
            height: 28,
            child: Tooltip(
              message: 'Mi ubicación',
              child: Container(
                key: const ValueKey('current-location-marker'),
                decoration: BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 6),
                  ],
                ),
              ),
            ),
          ),
        for (final group in groups)
          if (group.length == 1)
            placeMarker(group.single)
          else
            clusterMarker(group),
      ],
    );
  }

  List<List<MapPlace>> groupVisiblePlaces(MapCamera camera) {
    final viewport = Offset.zero & camera.nonRotatedSize;
    final groups = <Offset, List<MapPlace>>{};

    for (final place in places) {
      final position = camera.latLngToScreenOffset(place.position);
      if (!viewport.contains(position)) continue;

      // Cada grupo se identifica por la posición de su primer punto.
      var anchor = position;
      for (final groupPosition in groups.keys) {
        if ((position - groupPosition).distance <= clusterRadius) {
          anchor = groupPosition;
          break;
        }
      }
      groups.putIfAbsent(anchor, () => []).add(place);
    }

    return groups.values.toList();
  }

  Marker placeMarker(MapPlace place) => Marker(
    point: place.position,
    width: 52,
    height: 52,
    child: MapMarker(
      place: place,
      selected:
          selectedPlace?.id == place.id && selectedPlace?.kind == place.kind,
      onTap: () => onPlaceTap(place),
    ),
  );

  Marker clusterMarker(List<MapPlace> places) {
    final bounds = LatLngBounds.fromPoints([
      for (final place in places) place.position,
    ]);
    return Marker(
      point: bounds.center,
      width: 48,
      height: 48,
      child: Tooltip(
        message: '${places.length} puntos de movilidad',
        child: Material(
          color: mapDarkGreen,
          elevation: 4,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onClusterTap(places, bounds),
            child: Center(
              child: Text(
                '${places.length}',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
