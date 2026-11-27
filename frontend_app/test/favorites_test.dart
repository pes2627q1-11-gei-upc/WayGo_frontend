import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/data/repositories/demo_favorites_impl.dart';
import 'package:waygo/domain/adapters/favorites.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/controllers/favorites_bloc.dart';
import 'package:waygo/ui/screens/favorites_screen.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';

class ControlledFavorites implements Favorites {
  final store = DemoFavoritesImpl(initial: [favoriteDemoPlaces.first]);
  bool fail = true;
  Completer<void>? pending;
  int saves = 0;
  @override
  Future<List<MapPlace>> list() async {
    if (fail) throw Exception('Sin conexión');
    return store.list();
  }

  @override
  Future<void> save(MapPlace place) async {
    saves++;
    await pending?.future;
    if (fail) throw Exception('Sin conexión');
    await store.save(place);
  }

  @override
  Future<void> remove(MapPlace place) async {
    if (fail) throw Exception('Sin conexión');
    await store.remove(place);
  }
}

void main() {
  test(
    'guardar es idempotente y distingue estación y cargador con el mismo id',
    () async {
      final store = DemoFavoritesImpl(initial: []);
      final p = favoriteDemoPlaces.first;
      await store.save(p);
      await store.save(p);
      await store.save(
        MapPlace(
          id: p.id,
          name: 'Bici',
          position: p.position,
          kind: PlaceKind.bikeStation,
        ),
      );
      expect(await store.list(), hasLength(2));
      await store.remove(p);
      expect((await store.list()).single.kind, PlaceKind.bikeStation);
    },
  );
  test('conserva favoritos ante errores y bloquea envíos duplicados', () async {
    final source = ControlledFavorites()..fail = false;
    final bloc = FavoritesBloc(source);
    await bloc.load();
    source.fail = true;
    expect(await bloc.setFavorite(favoriteDemoPlaces.first, false), false);
    expect(bloc.places, hasLength(1));
    expect(bloc.error, contains('No se pudo quitar'));
    source.fail = false;
    source.pending = Completer<void>();
    final saving = bloc.setFavorite(favoriteDemoPlaces.last, true);
    expect(await bloc.setFavorite(favoriteDemoPlaces.last, true), false);
    source.pending!.complete();
    expect(await saving, true);
    expect(source.saves, 1);
    expect(bloc.places, hasLength(2));
    bloc.dispose();
  });
  testWidgets('solo elimina tras confirmar y no muestra deshacer', (
    tester,
  ) async {
    final store = DemoFavoritesImpl(initial: [favoriteDemoPlaces.first]);
    await tester.pumpWidget(
      MaterialApp(
        home: FavoritesScreen(source: store, onDestinationSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 ubicación guardada'), findsOneWidget);
    await tester.tap(find.byTooltip('Quitar de favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar de favoritos?'), findsOneWidget);
    expect(await store.list(), hasLength(1));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text(favoriteDemoPlaces.first.name), findsOneWidget);
    expect(await store.list(), hasLength(1));
    await tester.tap(find.byTooltip('Quitar de favoritos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no tienes favoritos'), findsOneWidget);
    expect(await store.list(), isEmpty);
    expect(find.text('Deshacer'), findsNothing);
  });
  testWidgets('un fallo al eliminar conserva el favorito y muestra el error', (
    tester,
  ) async {
    final source = ControlledFavorites()..fail = false;
    await tester.pumpWidget(
      MaterialApp(
        home: FavoritesScreen(source: source, onDestinationSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    source.fail = true;
    await tester.tap(find.byTooltip('Quitar de favoritos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text(favoriteDemoPlaces.first.name), findsOneWidget);
    expect(
      find.text('No se pudo quitar el favorito. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(await source.store.list(), hasLength(1));
  });
  testWidgets(
    'el corazón de detalles sincroniza la lista y conserva la navegación',
    (tester) async {
      final store = DemoFavoritesImpl(initial: [favoriteDemoPlaces.first]);
      int? destination;
      await tester.pumpWidget(
        MaterialApp(
          home: FavoritesScreen(
            source: store,
            onDestinationSelected: (index) => destination = index,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver detalles ›'));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceDetailsScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Quitar de favoritos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Favoritos').last);
      await tester.pumpAndSettle();
      expect(find.byType(PlaceDetailsScreen), findsNothing);
      expect(find.text('Todavía no tienes favoritos'), findsOneWidget);
      await tester.tap(find.text('Mapa'));
      expect(destination, 0);
    },
  );
  testWidgets('error de carga con reintento y fallo al abrir Maps', (
    tester,
  ) async {
    final source = ControlledFavorites();
    await tester.pumpWidget(
      MaterialApp(
        home: FavoritesScreen(
          source: source,
          onDestinationSelected: (_) {},
          openDirections: (_) async => throw Exception('Maps no disponible'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('No se pudieron cargar los favoritos. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    source.fail = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cómo llegar'));
    await tester.pumpAndSettle();
    expect(
      find.text('No se pudo abrir Google Maps. Inténtalo de nuevo.'),
      findsOneWidget,
    );
  });
  testWidgets('un invitado no ve los favoritos de demostración', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FavoritesScreen(
          isGuest: true,
          source: ControlledFavorites(),
          onDestinationSelected: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cuenta registrada'), findsOneWidget);
    expect(find.text('Cómo llegar'), findsNothing);
  });
  testWidgets('tarjetas con texto grande sin desbordamientos', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: FavoritesScreen(
          source: DemoFavoritesImpl(),
          onDestinationSelected: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(favoriteDemoPlaces.last.name),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
