import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../domain/models/map_place.dart';
import 'share_place_button.dart';

const mapDarkGreen = Color(0xFF174C3A);
const mapBrightGreen = Color(0xFF47AC3A);

// Un campo ausente se muestra como tal, sin completar información ficticia.
String mapText(String? value, String fallback) =>
    value == null || value.trim().isEmpty ? fallback : value;

class MapMarker extends StatelessWidget {
  const MapMarker({
    super.key,
    required this.place,
    required this.selected,
    required this.onTap,
  });

  final MapPlace place;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBike = place.kind == PlaceKind.bikeStation;
    final bikeLogo = isBike
        ? switch (place.bikeSystem?.trim().toLowerCase()) {
            'ambici' => Image.asset(
              'assets/images/ambici.png',
              excludeFromSemantics: true,
            ),
            'bicing' => SvgPicture.asset(
              'assets/images/bicing.svg',
              excludeFromSemantics: true,
            ),
            _ => null,
          }
        : null;
    final background = selected
        ? mapDarkGreen
        : isBike && bikeLogo == null
        ? mapBrightGreen
        : Colors.white;
    return Tooltip(
      message: mapText(place.name, context.l10n.nameUnavailable),
      child: Material(
        color: background,
        elevation: 4,
        shape: const CircleBorder(),
        child: InkWell(
          key: ValueKey('marker-${place.id}'),
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (bikeLogo != null)
                ClipOval(
                  child: SizedBox.square(
                    dimension: 44,
                    child: ColoredBox(color: Colors.white, child: bikeLogo),
                  ),
                )
              else
                Icon(
                  isBike ? Icons.pedal_bike : Icons.electric_bolt,
                  color: selected || isBike ? Colors.white : mapDarkGreen,
                  size: 26,
                ),
              if (place.available == false)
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
}

class MapPlaceCard extends StatelessWidget {
  const MapPlaceCard({
    super.key,
    required this.place,
    required this.onClose,
    required this.onDirections,
    required this.onDetails,
    this.demoData = true,
  });

  final MapPlace place;
  final VoidCallback onClose;
  final VoidCallback onDirections;
  final VoidCallback onDetails;
  final bool demoData;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('place-card'),
    padding: const EdgeInsets.fromLTRB(16, 8, 12, 14),
    decoration: BoxDecoration(
      color: mapDarkGreen,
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
                mapText(place.name, context.l10n.nameUnavailable),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: context.l10n.closeInformation,
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
              icon: const Icon(Icons.close, size: 18, color: Colors.white),
            ),
          ],
        ),
        Text(
          mapText(place.address, context.l10n.locationUnavailable),
          style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 12),
        ),
        const SizedBox(height: 9),
        Text(
          context.localizedPlaceText(place.availabilityText) ??
              (place.available == null
                  ? context.l10n.availabilityUnavailable
                  : place.available!
                  ? context.l10n.available
                  : context.l10n.unavailable),
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        const SizedBox(height: 5),
        Text(
          mapText(
            context.localizedPlaceText(place.summary),
            context.l10n.additionalInformationUnavailable,
          ),
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        const SizedBox(height: 5),
        if (demoData)
          Text(
            context.l10n.demoDataAndLocation,
            style: TextStyle(color: Color(0xFFDCE9DF), fontSize: 11),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: onDirections,
                style: FilledButton.styleFrom(backgroundColor: mapBrightGreen),
                child: Text(
                  context.l10n.directions,
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: onDetails,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFA4C5AD)),
                ),
                child: Text(
                  context.l10n.viewDetails,
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
            SharePlaceButton(place: place, demoData: demoData, color: Colors.white),
          ],
        ),
      ],
    ),
  );
}
