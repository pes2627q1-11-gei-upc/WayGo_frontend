import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:waygo/main.dart';
import 'package:waygo/ui/screens/home_screen.dart';
import 'package:waygo/ui/navigation/password_reset_route.dart';
import 'package:waygo/ui/screens/password_reset_screen.dart';

void main() {
  final baseUrl = Uri.parse('http://localhost:8080');

  testWidgets('El arranque normal conserva la pantalla de entrada', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(MyApp(backendBaseUrl: baseUrl));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(PasswordResetScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'El arranque mediante enlace abre la confirmación sin restaurar la sesión',
    (tester) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?uid=MQ&token=example-token';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(MyApp(backendBaseUrl: baseUrl));
      await tester.pumpAndSettle();
      expect(find.text('Elige tu nueva contraseña'), findsOneWidget);
      final screen = tester.widget<PasswordResetScreen>(
        find.byType(PasswordResetScreen),
      );
      expect(screen.link?.uid, 'MQ');
      expect(screen.baseUrl, baseUrl);
      expect(
        ModalRoute.of(tester.element(find.byType(PasswordResetScreen)))
            ?.settings
            .name,
        '/reset-password',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Un enlace recibido con la app abierta navega al formulario', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: const Scaffold(body: Text('Pantalla anterior')),
        onGenerateRoute: (settings) =>
            passwordResetRoute(settings.name, baseUrl),
      ),
    );
    key.currentState!.pushNamed('/reset-password?uid=MQ&token=example-token');
    await tester.pumpAndSettle();
    expect(find.text('Guardar nueva contraseña'), findsOneWidget);
    expect(find.text('Pantalla anterior'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
