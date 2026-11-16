import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/widgets/map_widgets.dart';

void main() {
  testWidgets('una ficha incompleta indica los datos que faltan', (
    tester,
  ) async {
    const place = MapPlace(
      id: 'sin-datos',
      name: '',
      position: LatLng(41.39, 2.17),
      kind: PlaceKind.charger,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapPlaceCard(
            place: place,
            demoData: false,
            onClose: () {},
            onDirections: () {},
            onDetails: () {},
          ),
        ),
      ),
    );

    expect(find.text('Nombre no disponible'), findsOneWidget);
    expect(find.text('Ubicación no disponible'), findsOneWidget);
    expect(find.text('Disponibilidad no disponible'), findsOneWidget);
    expect(find.text('Información adicional no disponible'), findsOneWidget);
    expect(find.text('Datos y ubicación de demostración'), findsNothing);
  });
}
