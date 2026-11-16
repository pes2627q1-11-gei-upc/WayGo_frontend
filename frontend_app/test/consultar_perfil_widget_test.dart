import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/auth_login.dart';
import 'package:waygo/domain/adapters/user_info_adp.dart';
import 'package:waygo/domain/entities/user_profile.dart';
import 'package:waygo/domain/models/auth_session.dart';
import 'package:waygo/domain/usecases/get_user_profile.dart';
import 'package:waygo/domain/usecases/update_user_profile.dart';
import 'package:waygo/ui/screens/consultar_perfil.dart';
import 'package:waygo/ui/screens/home_screen.dart';
import 'package:waygo/ui/widgets/common/waygo_bottom_navigation_bar.dart';

class UserInfoTest implements UserInfoAdp {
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
    String? username,
  ) async {
    return getProfile(accessToken);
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
  testWidgets('ConsultarPerfil muestra el botón Cerrar Sesión y la barra de navegación', (tester) async {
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
