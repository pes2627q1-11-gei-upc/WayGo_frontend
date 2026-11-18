// Matrícula ordinaria española: cuatro cifras y tres consonantes, sin Ñ ni Q.
// Aceptamos un espacio entre los bloques y guardamos siempre «1234 BCD».
String normalizeLicensePlate(String value) {
  final plate = value.trim().toUpperCase();
  final match = RegExp(r'^([0-9]{4})\s*([BCDFGHJKLMNPRSTVWXYZ]{3})$')
      .firstMatch(plate);
  return match == null ? plate : '${match[1]} ${match[2]}';
}

String? validateLicensePlate(String? value) {
  final plate = normalizeLicensePlate(value ?? '');
  if (plate.isEmpty) return 'Introduce la matrícula.';
  if (!RegExp(r'^[0-9]{4} [BCDFGHJKLMNPRSTVWXYZ]{3}$').hasMatch(plate)) {
    return 'Introduce 4 números y 3 consonantes, sin Ñ ni Q. Ej.: 1234 BCD.';
  }
  return null;
}
