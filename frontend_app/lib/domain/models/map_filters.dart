import 'map_place.dart';
import 'vehicle.dart';

enum MapCurrentType { ac, dc, mixed }

enum MapChargeSpeed { semiFast, fast, superFast }

enum MapPointStatus { open, closed, unknown }

enum MapChargerStatus { available, occupied, reserved, outOfOrder, unknown }

enum MapBikeSystem { bicing, ambici }

class MapConnector {
  const MapConnector(this.id, this.name);

  final String id;
  final String name;
}

class ChargingMapFilters {
  const ChargingMapFilters({
    this.currents = const {},
    this.speeds = const {},
    this.pointStatuses = const {},
    this.connectorIds = const {},
    this.chargerStatuses = const {},
    this.minPower,
    this.maxPrice,
  });

  final Set<MapCurrentType> currents;
  final Set<MapChargeSpeed> speeds;
  final Set<MapPointStatus> pointStatuses;
  final Set<String> connectorIds;
  final Set<MapChargerStatus> chargerStatuses;
  final double? minPower;
  final double? maxPrice;

  bool get isActive {
    return currents.isNotEmpty ||
        speeds.isNotEmpty ||
        pointStatuses.isNotEmpty ||
        connectorIds.isNotEmpty ||
        chargerStatuses.isNotEmpty ||
        minPower != null ||
        maxPrice != null;
  }
}

class BikeMapFilters {
  const BikeMapFilters({
    this.systems = const {},
    this.operational,
    this.minElectricBikes,
    this.minMechanicalBikes,
    this.minSlots,
  });

  final Set<MapBikeSystem> systems;
  final bool? operational;
  final int? minElectricBikes;
  final int? minMechanicalBikes;
  final int? minSlots;

  bool get isActive {
    return systems.isNotEmpty ||
        operational != null ||
        minElectricBikes != null ||
        minMechanicalBikes != null ||
        minSlots != null;
  }
}

class MapFilters {
  const MapFilters({
    this.kinds = const {},
    this.fastDcOnly = false,
    this.availableOnly = false,
    this.charging = const ChargingMapFilters(),
    this.bikes = const BikeMapFilters(),
    this.vehicle,
  });

  final Set<PlaceKind> kinds;
  final bool fastDcOnly;
  final bool availableOnly;
  final ChargingMapFilters charging;
  final BikeMapFilters bikes;
  final VehicleSpecs? vehicle;

  bool get hasChargingFilters {
    return fastDcOnly || charging.isActive || vehicle != null;
  }

  bool get isActive {
    return kinds.isNotEmpty ||
        availableOnly ||
        hasChargingFilters ||
        bikes.isActive;
  }
}
