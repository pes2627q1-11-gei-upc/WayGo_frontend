import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/models/bike_suitability.dart';
import 'package:waygo/l10n/app_localizations.dart';
import 'package:waygo/ui/widgets/bike_weather_banner.dart';

void main() {
  const longDescription =
      'Aquesta descripció meteorològica és prou llarga per adaptar-se a pantalles estretes sense desbordar-se i continuar sent llegible.';
  const longReason =
      'Ratxes de vent fortes a la zona durant bona part del trajecte recomanat.';

  for (final (level, label, color) in [
    (
      BikeSuitabilityLevel.notRecommended,
      'No se recomienda ir en bicicleta',
      const Color(0xFFC62828),
    ),
    (
      BikeSuitabilityLevel.withCaution,
      'Ve en bicicleta con precaución',
      const Color(0xFF9A6700),
    ),
    (
      BikeSuitabilityLevel.goodConditions,
      'Buenas condiciones para ir en bicicleta',
      const Color(0xFF2E7D32),
    ),
  ]) {
    testWidgets('representa $level con su color e icono', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: BikeWeatherBanner(
              suitability: BikeSuitability(
                level: level,
                description: 'Condiciones estables.',
                reasons: const [],
              ),
            ),
          ),
        ),
      );

      final banner = find.byKey(const ValueKey('bike-weather-banner'));
      expect(banner, findsOneWidget);
      expect(find.text(label), findsOneWidget);
      final icon = tester.widget<Icon>(
        find.descendant(of: banner, matching: find.byType(Icon)),
      );
      expect(icon.color, color);
      final container = tester.widget<Container>(banner);
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color!.a, 1);
    });
  }

  testWidgets('ajusta el mensaje en una pantalla estrecha sin recortarlo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: BikeWeatherBanner(
                suitability: BikeSuitability(
                  level: BikeSuitabilityLevel.notRecommended,
                  description: longDescription,
                  reasons: const [longReason],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    const warning = 'No se recomienda ir en bicicleta';
    expect(find.text(warning), findsOneWidget);
    final message = tester.widget<Text>(find.text(warning));
    expect(message.maxLines, isNull);
    expect(message.overflow, isNull);
    expect(find.textContaining(longDescription), findsNothing);
    expect(find.textContaining(longReason), findsNothing);
    expect(
      tester.getSize(find.byKey(const ValueKey('bike-weather-banner'))).height,
      greaterThan(36),
    );
    expect(tester.takeException(), isNull);
  });

  for (final (locale, title) in [
    ('es', 'No se recomienda ir en bicicleta'),
    ('ca', 'No es recomana anar amb bicicleta'),
    ('en', 'Cycling is not recommended'),
  ]) {
    testWidgets('traduce el banner al idioma $locale', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: BikeWeatherBanner(
              suitability: BikeSuitability(
                level: BikeSuitabilityLevel.notRecommended,
                description: 'Weather description',
                reasons: const ['Wind'],
              ),
            ),
          ),
        ),
      );

      expect(find.text(title), findsOneWidget);
      expect(find.text('Weather description'), findsNothing);
      expect(find.text('Wind'), findsNothing);
    });
  }
}
