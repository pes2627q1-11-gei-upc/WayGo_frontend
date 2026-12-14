import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/auth_login.dart';
import 'package:waygo/domain/adapters/user_info_adp.dart';
import 'package:waygo/domain/entities/user_profile.dart';
import 'package:waygo/domain/models/auth_session.dart';
import 'package:waygo/domain/usecases/get_user_profile.dart';
import 'package:waygo/domain/usecases/update_user_profile.dart';
import 'package:waygo/main.dart';
import 'package:waygo/ui/controllers/app_language.dart';
import 'package:waygo/ui/screens/consultar_perfil.dart';
import 'package:waygo/ui/screens/home_screen.dart';
import 'package:waygo/ui/widgets/common/waygo_bottom_navigation_bar.dart';

class UserInfoTest implements UserInfoAdp {
  final updatedLanguages = <String?>[];

  @override
  Future<UserProfile> getProfile(String accessToken) async {
    return const UserProfile(
      email: 'usuario@waygo.com',
      name: 'Usuario Test',
      username: 'usuario_test',
      language: 'es',
      languageDisplay: 'Español',
    );
  }

  @override
  Future<UserProfile> updateProfile(
    String accessToken,
    String? name,
    String? username, {
    String? language,
  }) async {
    updatedLanguages.add(language);
    return UserProfile(
      email: 'usuario@waygo.com',
      name: name ?? 'Usuario Test',
      username: username ?? 'usuario_test',
      language: language ?? 'es',
      languageDisplay: language ?? 'Español',
    );
  }
}

class AuthLoginTest implements AuthLogin {
  bool logoutLlamado = false;
  String? refreshRecibido;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthSession> loginWithGoogle({required String idToken}) async {
    throw UnimplementedError();
  }

  @override
  Future<void> logout({
    required String refreshToken,
    String? accessToken,
  }) async {
    logoutLlamado = true;
    refreshRecibido = refreshToken;
  }
}

void main() {
  testWidgets('El perfil aplica y conserva el idioma de la app', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final userInfo = UserInfoTest();
    final initialLanguage = AppLanguage();
    addTearDown(initialLanguage.dispose);
    final baseUrl = Uri.parse('http://localhost:8080');

    await initialLanguage.restore();
    await tester.pumpWidget(
      MyApp(backendBaseUrl: baseUrl, language: initialLanguage),
    );
    await tester.pumpAndSettle();
    expect(find.text('Registrarse'), findsOneWidget);

    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push<void>(
          MaterialPageRoute(
            builder: (_) => ConsultarPerfil(
              getUserProfile: GetUserProfile(userInfo),
              updateUserProfile: UpdateUserProfile(userInfo),
              accessToken: 'access-token-test',
            ),
          ),
        );
    await tester.pumpAndSettle();

    Future<void> tapLanguage(String label) async {
      final item = find.text(label);
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    expect(find.text('Castellano'), findsOneWidget);
    await tapLanguage('Idioma');
    expect(find.text('Català'), findsOneWidget);
    expect(find.text('Castellano'), findsWidgets);
    expect(find.text('English'), findsOneWidget);
    await tapLanguage('English');
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Personal details'), findsOneWidget);
    expect(find.text('Usuario Test'), findsOneWidget);

    await tapLanguage('Language');
    await tapLanguage('Castellano');
    expect(find.text('Idioma'), findsOneWidget);
    expect(find.text('Castellano'), findsOneWidget);

    await tapLanguage('Idioma');
    await tapLanguage('Català');
    expect(find.text('Dades personals'), findsOneWidget);
    expect(userInfo.updatedLanguages, ['en', 'es', 'ca']);

    await tester.pumpWidget(const SizedBox.shrink());
    final restoredLanguage = AppLanguage();
    addTearDown(restoredLanguage.dispose);
    await restoredLanguage.restore();
    await tester.pumpWidget(
      MyApp(backendBaseUrl: baseUrl, language: restoredLanguage),
    );
    await tester.pumpAndSettle();
    expect(find.text("Registra't"), findsOneWidget);
    expect(find.text('Continua com a convidat'), findsOneWidget);
  });

  testWidgets(
    'ConsultarPerfil muestra el botón Cerrar Sesión y la barra de navegación',
    (tester) async {
      final userInfo = UserInfoTest();
      final authLogin = AuthLoginTest();

    await tester.pumpWidget(
      MaterialApp(
        home: ConsultarPerfil(
          getUserProfile: GetUserProfile(userInfo),
          updateUserProfile: UpdateUserProfile(userInfo),
          accessToken: 'access-token-test',
          refreshToken: 'refresh-token-test',
          authLogin: authLogin,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Comprobar la presencia de la barra de navegación inferior con Perfil seleccionado
    expect(find.byType(WayGoBottomNavigationBar), findsOneWidget);
    expect(find.text('Perfil'), findsWidgets);

    // Comprobar el botón «Cerrar Sesión»
    final cerrarSesionFinder = find.text('Cerrar Sesión');
    expect(cerrarSesionFinder, findsOneWidget);

    // Comprobar icono de logout
    expect(find.byIcon(Icons.logout), findsOneWidget);
  });

  testWidgets('Pulsar Cerrar Sesión ejecuta el logout y redirige a HomeScreen', (tester) async {
    final userInfo = UserInfoTest();
    final authLogin = AuthLoginTest();

    await tester.pumpWidget(
      MaterialApp(
        home: ConsultarPerfil(
          getUserProfile: GetUserProfile(userInfo),
          updateUserProfile: UpdateUserProfile(userInfo),
          accessToken: 'access-token-test',
          refreshToken: 'refresh-token-test',
          authLogin: authLogin,
        ),
      ),
    );

    await tester.pumpAndSettle();

    final cerrarSesionFinder = find.text('Cerrar Sesión');
    await tester.ensureVisible(cerrarSesionFinder);
    await tester.pumpAndSettle();

    await tester.tap(cerrarSesionFinder);
    await tester.pumpAndSettle();

    // Debe llamar al adaptador de auth con el refresh token
    expect(authLogin.logoutLlamado, isTrue);
    expect(authLogin.refreshRecibido, 'refresh-token-test');

    // Debe redirigir a HomeScreen (pantalla inicial)
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
