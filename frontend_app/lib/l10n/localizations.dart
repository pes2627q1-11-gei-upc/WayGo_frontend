import 'package:flutter/widgets.dart';

import 'app_localizations.dart';
import 'app_messages.dart';
import 'place_localizations.dart';

extension WayGoLocalizations on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('es'));

  String? localizedPlaceText(String? text) => l10n.placeText(text);

  String? localizedMessage(String? message) =>
      message == null ? null : l10n.message(message);
}
