import 'package:intl/intl.dart';

import 'app_localizations.dart';

extension PlaceLocalizations on AppLocalizations {
  // Map repositories provide existing presentation fields alongside raw data.
  // Localize their known labels and keep external text, units and addresses.
  String? placeText(String? text) =>
      text?.split(' · ').map(_placeFragment).join(' · ');

  String _placeFragment(String text) => switch (text) {
    'Datos de carga' => chargingData,
    'Datos de la estación' => stationData,
    'Corriente' => current,
    'Velocidad' => speed,
    'Cargadores' => chargers,
    'Estado' => status,
    'Conector' => connector,
    'Potencia' => power,
    'Horario' => hours,
    'Precio' => price,
    'Precio por kWh' => pricePerKwh,
    'Precio por minuto' => pricePerMinute,
    'Coste de conexión' => connectionFee,
    'Aparcamiento por hora' => parkingPricePerHour,
    'Tiempo de cortesía' => parkingGracePeriod,
    'Recarga gratuita' => freeCharging,
    'Bicicletas mecánicas' => mechanicalBikes,
    'Bicicletas eléctricas' => electricBikes,
    'Anclajes disponibles' => availableDocks,
    'Capacidad' => capacity,
    'Red' => network,
    'Actualizado' => updated,
    'Punto abierto' => pointOpen,
    'Punto cerrado' => pointClosed,
    'Estación operativa' => stationOperational,
    'Fuera de servicio' => outOfService,
    'No disponible' => unavailable,
    'Abierto' => openLocation,
    'Cerrado' => closedLocation,
    'Semirrápido' => semiFastSpeed,
    'Rápido' => fastSpeed,
    'Ultrarrápido' => ultraFastSpeed,
    'Sin plazas libres' => noFreeSpaces,
    '24 horas' => allDay,
    _ => _placeQuantity(text),
  };

  String _placeQuantity(String text) {
    final money = _money.firstMatch(text);
    if (money != null) {
      final format = NumberFormat.simpleCurrency(
        locale: localeName,
        name: money[2],
        decimalDigits: 4,
      )..minimumFractionDigits = 2;
      return format.format(double.parse(money[1]!));
    }
    final price = _price.firstMatch(text);
    if (price != null) return unknownPriceUnit(price[1]!);

    final parts = _quantity.firstMatch(text);
    if (parts == null) {
      final freeSpaces = _freeSpaces.firstMatch(text);
      if (freeSpaces != null) {
        return freeSpaceCount(freeSpaces[1]!, freeSpaces[2]!);
      }
      final charger = _chargerNumber.firstMatch(text);
      if (charger != null) return chargerNumber(charger[1]!);
      if (text.startsWith('Estación de ') &&
          [
            'Bicing',
            'AMBici',
          ].contains(text.substring('Estación de '.length))) {
        return operatorStation(text.substring('Estación de '.length));
      }
      return text;
    }
    final value = parts[1]!;
    return switch (parts[2]!) {
      'cargador' || 'cargadores' =>
        value == '1' ? oneCharger : chargerCount(int.parse(value)),
      'eléctricas' => electricBikeCount(value),
      'mecánicas' => mechanicalBikeCount(value),
      'anclajes libres' => freeDockCount(value),
      'plazas' => spaceCount(value),
      'bicicletas disponibles' => availableBikeCount(value),
      _ => text,
    };
  }
}

final _quantity = RegExp(
  r'^(\d+) (cargador|cargadores|eléctricas|mecánicas|anclajes libres|plazas|bicicletas disponibles)$',
);
final _freeSpaces = RegExp(r'^(\d+) de (\d+) libres$');
final _chargerNumber = RegExp(r'^Cargador (\d+)$');
final _price = RegExp(r'^(\d+(?:[.,]\d+)?) \(unidad no indicada\)$');
final _money = RegExp(r'^(\d+(?:\.\d+)?) ([A-Z]{3})$');
