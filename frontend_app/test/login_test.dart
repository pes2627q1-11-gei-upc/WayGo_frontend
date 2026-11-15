import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/auth_login.dart';
import 'package:waygo/domain/models/auth_session.dart';
import 'package:waygo/ui/controllers/login_bloc.dart';
import 'package:waygo/ui/screens/login_screen.dart';

class MockAuthLogin implements AuthLogin {
  bool shouldSucceed = true;
  AuthApiException? exceptionToThrow;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    if (!shouldSucceed) {
      throw exceptionToThrow ??
          const AuthApiException(
            'El correo electrónico/usuario o la contraseña son incorrectos.',
            statusCode: 401,
          );
    }

    return const AuthSession(
      access: 'mock_access_jwt',
      refresh: 'mock_refresh_jwt',
      userId: 1,
      isGuest: false,
      loginMethod: 'password',
    );
  }

  @override
  Future<AuthSession> loginWithGoogle({
    required String idToken,
  }) async {
    if (!shouldSucceed) {
      throw exceptionToThrow ??
          const AuthApiException(
            'Error al iniciar sesión con Google.',
            statusCode: 401,
          );
    }

    return const AuthSession(
      access: 'mock_access_jwt',
      refresh: 'mock_refresh_jwt',
      userId: 1,
      isGuest: false,
      loginMethod: 'google',
    );
  }

  @override
  Future<void> logout({
    required String refreshToken,
    String? accessToken,
  }) async {}
}

void main() {
  group('LoginBloc Tests', () {
    test('Login success returns AuthSession', () async {
      final mock = MockAuthLogin()..shouldSucceed = true;
      final bloc = LoginBloc(mock);

      final session = await bloc.login(
        identifier: 'jfbescola@gmail.com',
        password: 'apache_12345',
      );

      expect(session, isNotNull);
      expect(session?.access, 'mock_access_jwt');
      expect(bloc.errorMessage, isNull);
    });

    test('Login failure sets errorMessage and clears session', () async {
      final mock = MockAuthLogin()..shouldSucceed = false;
      final bloc = LoginBloc(mock);

      final session = await bloc.login(
        identifier: 'wrong@gmail.com',
        password: 'wrong_password',
      );

      expect(session, isNull);
      expect(
        bloc.errorMessage,
        'El correo electrónico/usuario o la contraseña son incorrectos.',
      );
    });
  });

  group('LoginScreen Widget & Navigation Tests', () {
    testWidgets('Validation errors appear when submitting empty form',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LoginScreen(),
        ),
      );

      final submitButton = find.text('Continuar');
      expect(submitButton, findsOneWidget);

      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Introduce tu correo electrónico o usuario.'),
        findsOneWidget,
      );
      expect(
        find.text('Introduce tu contraseña.'),
        findsOneWidget,
      );
    });

    testWidgets('LoginScreen fills initialEmail when provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LoginScreen(initialEmail: 'unverified@example.com'),
        ),
      );

      expect(find.text('unverified@example.com'), findsOneWidget);
    });
  });
}
