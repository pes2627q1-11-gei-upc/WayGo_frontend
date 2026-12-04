import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../../domain/models/vehicle.dart';
import '../common/vehicle_brand_logo.dart';

class VehicleCard extends StatelessWidget {
  const VehicleCard({
    super.key,
    required this.vehicle,
    required this.expanded,
    required this.busy,
    required this.onToggle,
    required this.onSelect,
    required this.onDelete,
  });
  final Vehicle vehicle;
  final bool expanded;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    const dark = Color(0xFF2B4E3E);
    final foreground = expanded ? Colors.white : dark;
    final specs = vehicle.specs;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: expanded ? dark : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFBCD2B4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    VehicleBrandLogo(
                      imageUrl: vehicle.imageUrl,
                      brand: vehicle.brand,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vehicle.name,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            vehicle.licensePlate,
                            style: TextStyle(
                              color: foreground.withValues(alpha: 0.75),
                            ),
                          ),
                          if (vehicle.active)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2F1D8),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.check, size: 15, color: dark),
                                    SizedBox(width: 4),
                                    Text(
                                      context.l10n.active,
                                      style: TextStyle(
                                        color: dark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: foreground,
                    ),
                  ],
                ),
              ),
            ),
            if (expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF4E8),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          _SpecRow(
                            label: context.l10n.connectors,
                            value: specs.chargerTypes.isEmpty
                                ? context.l10n.unavailable
                                : specs.chargerTypes
                                      .map(
                                        (type) =>
                                            vehicleChargerTypes[type] ?? type,
                                      )
                                      .join(' · '),
                          ),
                          const Divider(height: 1),
                          _SpecRow(
                            label: context.l10n.maximumAcCharging,
                            value: formatVehicleQuantity(
                              specs.maxAcPowerKw,
                              'kW',
                            ),
                          ),
                          const Divider(height: 1),
                          _SpecRow(
                            label: context.l10n.maximumDcCharging,
                            value: formatVehicleQuantity(
                              specs.maxDcPowerKw,
                              'kW',
                            ),
                          ),
                          const Divider(height: 1),
                          _SpecRow(
                            label: context.l10n.batteryCapacity,
                            value: formatVehicleQuantity(
                              specs.batteryCapacityKwh,
                              'kWh',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (vehicle.active)
                      Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          context.l10n.usedOnMap,
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: context.l10n.deleteVehicle,
                          onPressed: busy ? null : onDelete,
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.white,
                          ),
                        ),
                        FilledButton(
                          onPressed: busy || vehicle.active ? null : onSelect,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF558B42),
                            disabledBackgroundColor: const Color(0xFF466A43),
                            disabledForegroundColor: Colors.white70,
                          ),
                          child: Text(
                            vehicle.active
                                ? context.l10n.selected
                                : context.l10n.select,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF2B4E3E),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(color: Color(0xFF2B4E3E)),
          ),
        ),
      ],
    ),
  );
}
