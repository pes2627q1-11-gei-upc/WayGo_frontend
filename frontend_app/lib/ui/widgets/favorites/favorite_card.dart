import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../../domain/models/map_place.dart';

class FavoriteCard extends StatelessWidget {
  const FavoriteCard({
    super.key,
    required this.place,
    required this.busy,
    required this.onRemove,
    required this.onDetails,
    required this.onDirections,
  });
  final MapPlace place;
  final bool busy;
  final VoidCallback onRemove, onDetails, onDirections;
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFE1E7DF)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  place.name,
                  style: const TextStyle(
                    color: Color(0xFF2B4E3E),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.removeFavorite,
                onPressed: busy ? null : onRemove,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFEAF4E8),
                ),
                icon: const Icon(
                  Icons.favorite,
                  color: Color(0xFF6BA747),
                  size: 22,
                ),
              ),
            ],
          ),
          Text(
            place.address ?? context.l10n.locationUnavailable,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const Divider(height: 22, color: Color(0xFFE9EDE7)),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    place.kind == PlaceKind.charger
                        ? Icons.ev_station_outlined
                        : Icons.pedal_bike,
                    size: 16,
                    color: const Color(0xFF2B4E3E),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.localizedPlaceText(place.summary) ??
                          context.l10n.informationUnavailable,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: place.available == false
                      ? const Color(0xFFF8ECE7)
                      : const Color(0xFFEAF4E8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  context.localizedPlaceText(place.availabilityText) ??
                      context.l10n.statusUnavailable,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF2B4E3E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: onDetails,
                  child: Text(
                    context.l10n.viewDetailsLink,
                    style: TextStyle(color: Color(0xFF2B4E3E)),
                  ),
                ),
                FilledButton(
                  onPressed: onDirections,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6BA747),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(context.l10n.directions),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
