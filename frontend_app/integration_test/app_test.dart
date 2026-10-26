import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
// Asegúrate de importar el archivo main de tu aplicación
import 'package:waygo_front/main.dart' as app; 

void main() {
  // Inicializa el binding necesario para interactuar con el motor de Flutter nativo
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Pruebas End-to-End (E2E)', () {
    testWidgets('La aplicación arranca y muestra la pantalla de inicio de sesión', (WidgetTester tester) async {
      // ACT: Levanta la aplicación completa
      app.main();
      
      // Espera a que terminen todas las animaciones y renderizados iniciales
      await tester.pumpAndSettle();

      // ASSERT: Verifica que el texto o logo principal de WayGo está en pantalla[cite: 30]
      expect(find.text('WayGo'), findsWidgets);
      expect(find.text('Log in'), findsOneWidget); // Verifica el botón de login[cite: 30]
    });
  });
}