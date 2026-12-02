import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:waygo/ui/widgets/system_bars.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/data/repositories/demo_favorites_impl.dart';
import 'package:waygo/ui/controllers/favorites_bloc.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'respeta las barras del sistema en modo ${dark ? 'oscuro' : 'claro'}',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => SystemBars(
              child: Theme(data: ThemeData.light(), child: child!),
            ),
            home: PlaceDetailsScreen(
              place: const MapPlace(
                id: '3',
                name: 'Estación',
                position: LatLng(41.4, 2.2),
                kind: PlaceKind.bikeStation,
              ),
              onDirections: () {},
              onDestinationSelected: (_) {},
            ),
          ),
        );
        final bars = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find
              .descendant(
                of: find.byType(SystemBars),
                matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
              )
              .first,
        );
        expect(
          bars.value.systemNavigationBarIconBrightness,
          dark ? Brightness.light : Brightness.dark,
        );
        expect(
          Theme.of(tester.element(find.byType(PlaceDetailsScreen))).brightness,
          Brightness.light,
        );
        expect(find.text('Ubicación no disponible'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'muestra datos de estación y permite guardar un favorito de demostración',
    (tester) async {
      final favorites = FavoritesBloc(DemoFavoritesImpl(initial: []));
      addTearDown(favorites.dispose);
      var directions = 0;
      int? destination;
      await tester.pumpWidget(
        MaterialApp(
          home: PlaceDetailsScreen(
            place: const MapPlace(
              id: '1',
              name: 'Bicing Poblenou',
              address: 'Carrer de Pujades',
              position: LatLng(41.4, 2.2),
              kind: PlaceKind.bikeStation,
              availabilityText: 'Estación operativa',
              infoSections: [
                PlaceInfoSection('Datos de la estación', {
                  'Bicicletas mecánicas': '8',
                  'Bicicletas eléctricas': '4',
                  'Anclajes disponibles': '0',
                }),
              ],
            ),
            favoritesBloc: favorites,
            onDirections: () => directions++,
            onDestinationSelected: (index) => destination = index,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('8'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('Reseñas'), findsNothing);
      expect(find.byIcon(Icons.star), findsNothing);
      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await tester.pump();
      expect(find.text('Guardado en favoritos.'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Cómo llegar').hitTestable(),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Cómo llegar'));
      expect(directions, 1);
      await tester.tap(find.text('Perfil'));
      expect(destination, 3);
    },
  );

  testWidgets('admite cargadores múltiples y texto grande sin desbordar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: PlaceDetailsScreen(
          place: const MapPlace(
            id: '2',
            name: 'Punto de carga con nombre largo',
            position: LatLng(41.4, 2.2),
            kind: PlaceKind.charger,
            infoSections: [
              PlaceInfoSection('Cargador 1', {
                'Conector': 'CCS Combo 2',
                'Potencia': '150 kW',
              }),
              PlaceInfoSection('Cargador 2', {
                'Conector': 'Tipo 2',
                'Potencia': '22 kW',
              }),
            ],
          ),
          onDirections: () {},
          onDestinationSelected: (_) {},
        ),
      ),
    );
    expect(find.text('150 kW'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('22 kW'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('22 kW'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
