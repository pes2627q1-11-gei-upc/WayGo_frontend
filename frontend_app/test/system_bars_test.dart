import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/ui/widgets/system_bars.dart';

void main() {
  testWidgets('System bars follow system brightness and protect route content', (
    tester,
  ) async {
    tester.view.padding = FakeViewPadding(top: 24, bottom: 24);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: ThemeMode.system,
      builder: (context, child) => SystemBars(child: child!),
      home: Scaffold(appBar: AppBar(title: const Text('Route'))),
    ));
    await tester.pumpAndSettle();

    SystemUiOverlayStyle style() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.descendant(
            of: find.byType(SystemBars),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ).first,
        )
        .value;

    expect(style().statusBarIconBrightness, Brightness.dark);
    expect(style().systemNavigationBarIconBrightness, Brightness.dark);
    expect(tester.getTopLeft(find.byType(Scaffold)).dy, 24);
    expect(tester.getBottomRight(find.byType(Scaffold)).dy,
        tester.view.physicalSize.height - 24);
    // The route AppBar cannot override the style sampled at the system edge.
    final layer = tester.layerListOf(find.byType(SystemBars))
        .whereType<AnnotatedRegionLayer<SystemUiOverlayStyle>>().first;
    expect(layer.value.statusBarIconBrightness, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(style().statusBarIconBrightness, Brightness.light);
    expect(style().systemNavigationBarIconBrightness, Brightness.light);
    final background = tester.widget<ColoredBox>(find.descendant(
      of: find.byType(SystemBars), matching: find.byType(ColoredBox),
    ).first);
    expect(background.color, const Color(0xFF121212));
  });
}
