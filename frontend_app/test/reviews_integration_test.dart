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
  testWidgets('publica con valoración sola y recarga', (tester) async {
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
    expect(source.loads, 2);
  });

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
