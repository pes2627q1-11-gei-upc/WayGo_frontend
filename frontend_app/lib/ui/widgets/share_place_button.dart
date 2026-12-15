import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../domain/models/map_place.dart';
import '../navigation/place_link.dart';

class SharePlaceButton extends StatelessWidget {
  const SharePlaceButton({
    super.key,
    required this.place,
    required this.demoData,
    this.color,
  });

  final MapPlace place;
  final bool demoData;
  final Color? color;

  static const _channel = MethodChannel('waygo/place_share');

  @override
  Widget build(BuildContext context) {
    final link = PlaceLink.fromPlace(place);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android ||
        demoData || link == null) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: context.l10n.share,
      color: color,
      icon: const Icon(Icons.share),
      onPressed: () async {
        try {
          await _channel.invokeMethod<void>(
            'share',
            link.message(
              place.name,
              typeLabel: link.type == PlaceLinkType.carga
                  ? context.l10n.chargingPoint
                  : null,
            ),
          );
        } on PlatformException {
          if (context.mounted) _showError(context);
        } on MissingPluginException {
          if (context.mounted) _showError(context);
        }
      },
    );
  }

  void _showError(BuildContext context) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.shareMenuError)));
  }
}
