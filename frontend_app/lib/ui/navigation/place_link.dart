import 'package:flutter/widgets.dart';

import '../../domain/models/map_place.dart';

enum PlaceLinkType {
  bicing('Bicing'),
  ambici('AMBici'),
  carga('Punto de carga');

  const PlaceLinkType(this.label);

  final String label;

  PlaceKind get kind =>
      this == carga ? PlaceKind.charger : PlaceKind.bikeStation;
}

class PlaceLink {
  const PlaceLink(this.type, this.id);

  static const host = 'waygo-c5637.web.app';

  final PlaceLinkType type;
  final String id;

  Uri get uri => Uri(
    scheme: 'https',
    host: host,
    pathSegments: ['lugares', type.name, id],
  );

  static PlaceLink? fromPlace(MapPlace place) {
    final type = place.kind == PlaceKind.charger
        ? PlaceLinkType.carga
        : switch (place.bikeSystem?.toLowerCase()) {
            'bicing' => PlaceLinkType.bicing,
            'ambici' => PlaceLinkType.ambici,
            _ => null,
          };
    if (type == null || !_validId(place.id)) return null;
    return PlaceLink(type, place.id);
  }

  static bool _validId(String id) =>
      id.isNotEmpty &&
      id.length <= 100 &&
      !id.contains(RegExp(r'[./\\\x00-\x20]'));

  static PlaceLink? parse(Uri uri) {
    if ((uri.hasScheme || uri.hasAuthority) &&
        (uri.scheme != 'https' || uri.host != host ||
            uri.port != 443 || uri.userInfo.isNotEmpty)) {
      return null;
    }
    if (!uri.path.startsWith('/lugares/') || uri.hasQuery || uri.hasFragment) {
      return null;
    }
    final parts = uri.pathSegments;
    if (parts.length != 3 || !_validId(parts[2])) return null;
    for (final type in PlaceLinkType.values) {
      if (parts[1] == type.name) return PlaceLink(type, parts[2]);
    }
    return null;
  }

  String message(String placeName, {String? typeLabel}) =>
      '$placeName (${typeLabel ?? type.label})\n$uri';
}

final placeLinks = PlaceLinkDispatcher();

class PlaceLinkDispatcher with WidgetsBindingObserver {
  final _receivers = <bool Function(PlaceLink)>[];
  PlaceLink? _pending;

  void attach(bool Function(PlaceLink) receiver) {
    _receivers.add(receiver);
    _scheduleDelivery();
  }

  void detach(bool Function(PlaceLink) receiver) => _receivers.remove(receiver);

  bool receive(Uri uri) {
    final link = PlaceLink.parse(uri);
    if (link == null) return false;
    _pending = link;
    _scheduleDelivery();
    return true;
  }

  void _scheduleDelivery() {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      final link = _pending;
      if (link == null) return;
      for (final receiver in _receivers.reversed) {
        if (receiver(link)) {
          _pending = null;
          break;
        }
      }
    });
    binding.ensureVisualUpdate();
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async =>
      receive(routeInformation.uri);

  @override
  Future<bool> didPushRoute(String route) async {
    final uri = Uri.tryParse(route);
    return uri != null && receive(uri);
  }
}
