import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/l10n/localizations.dart';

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

  static const clusterRadius = 64.0;
  static const clusterDetailZoom = 13.0;
  static const overviewCellSize = 64.0;
  static const markerSize = 52.0;

  final List<MapPlace> places;
  final MapPlace? selectedPlace;
  final LatLng? currentLocation;
  final ValueChanged<MapPlace> onPlaceTap;
  final ValueChanged<LatLngBounds> onClusterTap;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return MarkerLayer(
      markers: [
        if (currentLocation case final location?)
          Marker(
            point: location,
            width: 28,
            height: 28,
            child: Tooltip(
              message: context.l10n.myLocation,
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
        if (camera.zoom < clusterDetailZoom)
          ...overviewMarkers(context, camera)
        else if (camera.zoom >= (camera.maxZoom ?? double.infinity))
          for (final place in places) placeMarker(place)
        else
          for (final group in groupVisiblePlaces(camera))
            if (group.length == 1)
              placeMarker(group.single)
            else
              clusterMarker(context, group),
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
    width: markerSize,
    height: markerSize,
    child: MapMarker(
      place: place,
      selected:
          selectedPlace?.id == place.id && selectedPlace?.kind == place.kind,
      onTap: () => onPlaceTap(place),
    ),
  );

  LatLngBounds groupBounds(List<MapPlace> places) =>
      LatLngBounds.fromPoints([for (final place in places) place.position]);

  Iterable<Marker> overviewMarkers(
    BuildContext context,
    MapCamera camera,
  ) sync* {
    const gridZoom = clusterDetailZoom - 1;
    final cells = <(int, int)>{};

    // La cuadrícula pertenece al mapa, así que no cambia al mover la cámara.
    for (final place in places) {
      final pixel = camera.projectAtZoom(place.position, gridZoom);
      final x = (pixel.dx / overviewCellSize).floor();
      final y = (pixel.dy / overviewCellSize).floor();
      if (!cells.add((x, y))) continue;

      final center = camera.unprojectAtZoom(
        Offset((x + 0.5) * overviewCellSize, (y + 0.5) * overviewCellSize),
        gridZoom,
      );
      yield overviewMarker(context, center, ValueKey((x, y)));
    }
  }

  Marker overviewMarker(BuildContext context, LatLng center, Key key) => Marker(
    key: key,
    point: center,
    width: 44,
    height: 44,
    child: Tooltip(
      message: context.l10n.zoomToArea,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => onClusterTap(LatLngBounds(center, center)),
          child: const Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mapDarkGreen,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: 10),
            ),
          ),
        ),
      ),
    ),
  );

  Marker clusterMarker(BuildContext context, List<MapPlace> places) {
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(9)),
    );
    final bikeCount = places.where(
      (place) => place.kind == PlaceKind.bikeStation,
    ).length;
    final chargerCount = places.length - bikeCount;
    final label = [
      if (bikeCount > 0)
        bikeCount == 1
            ? context.l10n.oneBikeStation
            : context.l10n.bikeStationCount(bikeCount),
      if (chargerCount > 0)
        chargerCount == 1
            ? context.l10n.oneCharger
            : context.l10n.chargerCount(chargerCount),
    ].join(' · ');
    return Marker(
      point: places.first.position,
      width: 54,
      height: 54,
      child: Tooltip(
        message: label,
        child: Material(
          color: mapDarkGreen,
          elevation: 4,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: () => onClusterTap(groupBounds(places)),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (bikeCount > 0) clusterCount(Icons.pedal_bike, bikeCount),
                    if (chargerCount > 0)
                      clusterCount(Icons.electric_bolt, chargerCount),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget clusterCount(IconData icon, int count) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: Colors.white),
      const SizedBox(width: 4),
      Text(
        '$count',
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
