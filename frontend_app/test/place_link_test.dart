import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/navigation/place_link.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/ui/widgets/map_widgets.dart';

const _channel = MethodChannel('waygo/place_share');

void main() {
  for (final (type, id, system, name) in [
    (PlaceLinkType.bicing, 'bicing_121', 'Bicing', 'C/ CASTILLEJOS, 258'),
    (PlaceLinkType.ambici, 'ambici_522309537', 'AMBici', 'Poal'),
    (PlaceLinkType.carga, 'ev_d73bdc74-68dd-434f-b648-8370ea21dceb', null,
      'Ayuntamiento de Mequinenza'),
  ]) {
    testWidgets('comparte el mismo mensaje desde el mapa y la ficha: ${type.name}',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final messenger = tester.binding.defaultBinaryMessenger;
        final messages = <String>[];
        var fail = false;
        messenger.setMockMethodCallHandler(_channel, (call) async {
          expect(call.method, 'share');
          if (fail) throw PlatformException(code: 'share_unavailable');
          messages.add(call.arguments as String);
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));

        final place = MapPlace(
          id: id,
          name: name,
          position: const LatLng(41, 2),
          kind: type.kind,
          bikeSystem: system,
        );
        final url = 'https://waygo-c5637.web.app/lugares/${type.name}/$id';
        final expected = '$name (${type.label})\n$url';
        final parsed = PlaceLink.parse(Uri.parse(url));
        expect(parsed?.id, id);
        expect(parsed?.type, type);

        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: MapPlaceCard(
              place: place,
              demoData: false,
              onClose: () {},
              onDirections: () {},
              onDetails: () {},
            ),
          ),
        ));
        await tester.tap(find.byTooltip('Compartir'));
        await tester.pump();
        expect(find.byType(MapPlaceCard), findsOneWidget);

        await tester.pumpWidget(MaterialApp(
          home: PlaceDetailsScreen(
            place: place,
            isGuest: true,
            onDirections: () {},
            onDestinationSelected: (_) {},
          ),
        ));
        await tester.tap(find.byTooltip('Compartir'));
        await tester.pump();
        expect(find.byType(PlaceDetailsScreen), findsOneWidget);
        expect(messages, [expected, expected]);

        fail = true;
        await tester.tap(find.byTooltip('Compartir'));
        await tester.pump();
        expect(find.text('No se pudo abrir el menú para compartir.'), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('retiene un enlace hasta el mapa y consume cada entrada una vez',
      (tester) async {
    final dispatcher = PlaceLinkDispatcher();
    final received = <PlaceLink>[];
    expect(dispatcher.receive(Uri.parse('/reset-password')), isFalse);
    expect(dispatcher.receive(Uri.parse('https://otro.test/lugares/bicing/1')),
        isFalse);
    expect(dispatcher.receive(Uri.parse('/lugares/bicing/a%2Fb')), isFalse);
    expect(dispatcher.receive(Uri.parse('/lugares/bicing/bicing_121')), isTrue);
    await tester.pump();
    expect(received, isEmpty);

    dispatcher.attach((link) {
      received.add(link);
      return true;
    });
    await tester.pump();
    await tester.pump();
    expect(received.map((link) => link.id), ['bicing_121']);
    expect(await dispatcher.didPushRouteInformation(
      RouteInformation(uri: Uri.parse('/lugares/ambici/ambici_522309537')),
    ), isTrue);
    await tester.pump();
    await tester.pump();
    expect(received.map((link) => link.id), ['bicing_121', 'ambici_522309537']);
  });
}
