import 'package:flutter/material.dart';

import '../../domain/models/bike_suitability.dart';
import '../../l10n/localizations.dart';

class BikeWeatherBanner extends StatelessWidget {
  const BikeWeatherBanner({super.key, required this.suitability});

  final BikeSuitability suitability;

  @override
  Widget build(BuildContext context) {
    final (title, color, backgroundColor, icon) = switch (suitability.level) {
      BikeSuitabilityLevel.notRecommended => (
        context.l10n.bikeWeatherNotRecommended,
        const Color(0xFFC62828),
        const Color(0xFFFFEBEE),
        Icons.warning_amber_rounded,
      ),
      BikeSuitabilityLevel.withCaution => (
        context.l10n.bikeWeatherWithCaution,
        const Color(0xFF9A6700),
        const Color(0xFFFFF3CD),
        Icons.info_outline_rounded,
      ),
      BikeSuitabilityLevel.goodConditions => (
        context.l10n.bikeWeatherGoodConditions,
        const Color(0xFF2E7D32),
        const Color(0xFFE8F5E9),
        Icons.pedal_bike_rounded,
      ),
    };

    return Semantics(
      liveRegion: true,
      label: title,
      child: Container(
        key: const ValueKey('bike-weather-banner'),
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.55)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                softWrap: true,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
