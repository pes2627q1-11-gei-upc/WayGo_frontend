import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/place_reviews.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/models/place_review.dart';
import 'package:waygo/domain/models/review_draft.dart';
import 'package:waygo/l10n/app_localizations.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/ui/screens/write_review_screen.dart';

const place = MapPlace(
  id: 'bicing_2',
  name: 'Bicing',
  position: LatLng(41.4, 2.2),
  kind: PlaceKind.bikeStation,
);

class FakeReviews implements PlaceReviews {
  bool fail = false;
  bool failDelete = false;
  int deletes = 0;
  final rows = <PlaceReview>[];
  int loads = 0;
  @override
  bool get isDemo => false;
  @override
  Future<List<PlaceReview>> list(String pointId) async {
    loads++;
    if (fail) throw StateError('offline');
    return List.of(rows);
  }

  @override
  Future<void> publish(ReviewDraft draft) async {
    rows.add(
      PlaceReview(
        id: '1',
        author: 'user',
        rating: draft.rating,
        comment: draft.comment,
        createdAt: DateTime(2026, 12, 2),
        isOwn: true,
      ),
    );
  }

  @override
  Future<void> update(String reviewId, ReviewDraft draft) async {
    final index = rows.indexWhere((r) => r.id == reviewId && r.isOwn);
    if (index < 0) throw StateError('unknown');
    final original = rows[index];
    rows[index] = PlaceReview(
      id: original.id,
      author: original.author,
      rating: draft.rating,
      comment: draft.comment,
      createdAt: original.createdAt,
      isOwn: true,
    );
  }

  @override
  Future<void> delete(String reviewId) async {
    deletes++;
    if (failDelete) throw StateError('offline');
    rows.removeWhere((r) => r.id == reviewId && r.isOwn);
  }

  @override
  void dispose() {}
}

Widget app(FakeReviews source, {String language = 'es', bool guest = false}) =>
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PlaceDetailsScreen(
        place: place,
        reviewSource: source,
        isGuest: guest,
        onDirections: () {},
        onDestinationSelected: (_) {},
      ),
    );

void main() {
  testWidgets('confirma la eliminación y actualiza valoración y lista', (
    tester,
  ) async {
    final source = FakeReviews()
      ..rows.add(
        PlaceReview(
          id: '1',
          author: 'user',
          rating: 5,
          comment: 'Mi reseña',
          createdAt: DateTime(2026, 12, 2),
          isOwn: true,
        ),
      )
      ..rows.add(
        PlaceReview(
          id: '2',
          author: 'other',
          rating: 3,
          comment: 'Otra reseña',
          createdAt: DateTime(2026, 12, 2),
          isOwn: false,
        ),
      );
    await tester.pumpWidget(app(source));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Eliminar reseña').hitTestable(),
      100,
    );
    expect(find.byTooltip('Eliminar reseña'), findsOneWidget);
    await tester.tap(find.byTooltip('Eliminar reseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(source.deletes, 0);
    await tester.tap(find.byTooltip('Eliminar reseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar reseña'));
    await tester.pumpAndSettle();
    expect(source.deletes, 1);
    expect(source.rows.single.id, '2');
    expect(find.text('Mi reseña'), findsNothing);
    expect(find.text('Otra reseña'), findsOneWidget);
    expect(find.text('3,0 · 1 reseñas'), findsOneWidget);
  });

  testWidgets('si falla la eliminación se conserva la reseña', (tester) async {
    final source = FakeReviews()
      ..failDelete = true
      ..rows.add(
        PlaceReview(
          id: '1',
          author: 'user',
          rating: 4,
          comment: 'Mi reseña',
          createdAt: DateTime(2026, 12, 2),
          isOwn: true,
        ),
      );
    await tester.pumpWidget(app(source));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Eliminar reseña').hitTestable(),
      100,
    );
    await tester.tap(find.byTooltip('Eliminar reseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar reseña'));
    await tester.pumpAndSettle();
    expect(source.rows, hasLength(1));
    expect(find.text('Mi reseña'), findsOneWidget);
    expect(
      find.text('No se pudo eliminar la reseña. Inténtalo de nuevo.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'publica con valoración sola, recarga y edita una reseña propia',
    (tester) async {
      final source = FakeReviews();
      await tester.pumpWidget(app(source));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Escribir reseña').hitTestable(),
        100,
      );
      await tester.tap(find.text('Escribir reseña'));
      await tester.pumpAndSettle();
      expect(find.byType(WriteReviewScreen), findsOneWidget);
      await tester.tap(find.byTooltip('4 de 5 estrellas'));
      await tester.scrollUntilVisible(
        find.text('Publicar reseña').hitTestable(),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Publicar reseña'));
      await tester.pumpAndSettle();
      expect(source.rows.single.comment, '');
      expect(source.rows.single.rating, 4);
      await tester.scrollUntilVisible(
        find.byTooltip('Editar reseña').hitTestable(),
        100,
      );
      await tester.tap(find.byTooltip('Editar reseña'));
      await tester.pumpAndSettle();
      expect(find.text('4 de 5 estrellas'), findsOneWidget);
      await tester.tap(find.byTooltip('5 de 5 estrellas'));
      await tester.enterText(find.byType(TextField), 'Ahora está mejor.');
      await tester.scrollUntilVisible(
        find.text('Guardar cambios').hitTestable(),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      expect(source.rows.single.rating, 5);
      expect(source.rows.single.comment, 'Ahora está mejor.');
      expect(source.loads, 3);
      expect(find.text('Ahora está mejor.'), findsOneWidget);
    },
  );

  testWidgets('muestra errores, permite reintentar y respeta el catalán', (
    tester,
  ) async {
    final source = FakeReviews()..fail = true;
    await tester.pumpWidget(app(source, language: 'ca', guest: true));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Torna-ho a provar').hitTestable(),
      100,
    );
    expect(find.text("No s'han pogut carregar les ressenyes."), findsOneWidget);
    source.fail = false;
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    expect(find.text('Encara no hi ha ressenyes.'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Escriure ressenya'),
          )
          .onPressed,
      isNull,
    );
  });
}
