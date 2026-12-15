import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/models/map_place.dart';

void main() {
  group('MapPlace.canRequestAvailability', () {
    const defaultPos = LatLng(41.4, 2.1);

    group('Puntos de carga (PlaceKind.charger)', () {
      test('permite aviso si no está disponible (available == false)', () {
        const charger = MapPlace(
          id: 'ch_1',
          name: 'Cargador ocupado',
          position: defaultPos,
          kind: PlaceKind.charger,
          available: false,
        );
        expect(charger.canRequestAvailability, isTrue);
      });

      test('no permite aviso si está disponible (available == true)', () {
        const charger = MapPlace(
          id: 'ch_2',
          name: 'Cargador libre',
          position: defaultPos,
          kind: PlaceKind.charger,
          available: true,
        );
        expect(charger.canRequestAvailability, isFalse);
      });

      test('no permite aviso si el estado es desconocido o nulo (available == null)', () {
        const charger = MapPlace(
          id: 'ch_3',
          name: 'Cargador estado desconocido',
          position: defaultPos,
          kind: PlaceKind.charger,
          available: null,
        );
        expect(charger.canRequestAvailability, isFalse);
      });
    });

    group('Estaciones de bicicleta (PlaceKind.bikeStation - Bicing / AMBici)', () {
      test('permite aviso si está operativa (available == true) y tiene 0 bicicletas', () {
        const station = MapPlace(
          id: 'bicing_1',
          name: 'Bicing 1',
          position: defaultPos,
          kind: PlaceKind.bikeStation,
          available: true,
          availableBikes: 0,
        );
        expect(station.canRequestAvailability, isTrue);
      });

      test('no permite aviso si está operativa pero tiene más de 0 bicicletas', () {
        const station = MapPlace(
          id: 'bicing_2',
          name: 'Bicing 2',
          position: defaultPos,
          kind: PlaceKind.bikeStation,
          available: true,
          availableBikes: 4,
        );
        expect(station.canRequestAvailability, isFalse);
      });

      test('no permite aviso si el recuento de bicicletas es nulo', () {
        const station = MapPlace(
          id: 'bicing_3',
          name: 'Bicing 3',
          position: defaultPos,
          kind: PlaceKind.bikeStation,
          available: true,
          availableBikes: null,
        );
        expect(station.canRequestAvailability, isFalse);
      });

      test('no permite aviso si la estación está fuera de servicio (available == false) aunque tenga 0 bicis', () {
        const station = MapPlace(
          id: 'bicing_4',
          name: 'Bicing fuera de servicio',
          position: defaultPos,
          kind: PlaceKind.bikeStation,
          available: false,
          availableBikes: 0,
        );
        expect(station.canRequestAvailability, isFalse);
      });

      test('no permite aviso si el estado operativo es desconocido (available == null)', () {
        const station = MapPlace(
          id: 'bicing_5',
          name: 'Bicing estado desconocido',
          position: defaultPos,
          kind: PlaceKind.bikeStation,
          available: null,
          availableBikes: 0,
        );
        expect(station.canRequestAvailability, isFalse);
      });
    });
  });
}
