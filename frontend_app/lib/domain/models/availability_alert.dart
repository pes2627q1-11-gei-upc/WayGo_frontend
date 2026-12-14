import 'package:flutter/foundation.dart';
import 'map_place.dart';

/// Cambios recibidos por push y apertura pendiente hasta disponer del mapa.
class AvailabilityAlertEvents extends ChangeNotifier {
  static final instance = AvailabilityAlertEvents();
  PendingAvailabilityAlert? _pending;
  final Set<int> _deliveredIds = {};
  bool wasDelivered(int id) => _deliveredIds.contains(id);

  bool receive(Map<String, dynamic> data, {bool open = false}) {
    final id = int.tryParse('${data['alert_id']}');
    final pointId = data['point_id'];
    final kind = data['kind'];
    if (id == null || pointId is! String || pointId.trim().isEmpty ||
        (kind != 'bike' && kind != 'charging')) {
      return false;
    }
    _deliveredIds.add(id);
    if (open) {
      _pending = PendingAvailabilityAlert(
        id: id, pointId: pointId, pointName: '', kind: kind as String);
    }
    notifyListeners();
    return true;
  }

  PendingAvailabilityAlert? takePending() {
    final pending = _pending;
    _pending = null;
    return pending;
  }

  void clear() {
    _pending = null;
    _deliveredIds.clear();
  }
}

class PendingAvailabilityAlert {
  const PendingAvailabilityAlert({
    required this.id,
    required this.pointId,
    required this.pointName,
    required this.kind,
    this.delivered = false,
  });

  final int id;
  final String pointId;
  final String pointName;
  final String kind;
  final bool delivered;

  bool matchesPlace(MapPlace place) =>
      pointId == place.id &&
      kind == (place.kind == PlaceKind.bikeStation ? 'bike' : 'charging');
}
