import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

class VehicleBrandLogo extends StatelessWidget {
  const VehicleBrandLogo({
    super.key,
    this.imageUrl,
    this.brand,
    this.size = 52,
  });
  final String? imageUrl;
  final String? brand;
  final double size;
  @override
  Widget build(BuildContext context) {
    const fallback = Icon(
      Icons.directions_car_outlined,
      color: Color(0xFF558B42),
      size: 24,
    );
    final url = Uri.tryParse(imageUrl ?? '');
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: url == null || !['http', 'https'].contains(url.scheme)
          ? fallback
          : Image.network(
              url.toString(),
              fit: BoxFit.contain,
              semanticLabel: context.l10n.vehicleBrandLogo(
                brand ?? context.l10n.vehicle,
              ),
              errorBuilder: (_, error, stack) => fallback,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : fallback,
            ),
    );
  }
}
