import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/auth_register.dart';
import 'package:waygo/ui/controllers/register_bloc.dart';
import 'package:waygo/ui/screens/register_screen.dart';

class MockAuthRegister implements AuthRegister {
  bool shouldSucceed = true;
  AuthApiException? apiExceptionToThrow;

  @override
  Future<void> registerUser({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    if (!shouldSucceed) {
      throw apiExceptionToThrow ??
          const AuthApiException(
            'Por favor, corrige los errores en el formulario.',
            fieldErrors: {
              'email': 'Este correo electrónico ya está registrado.',
            },
          );
    }
  }

  @override
  Future<String> verifyCode({
    required String email,
    required String code,
  }) async {
    if (code == '123456') {
      return 'mock_access_token';
    }
    throw const AuthApiException('Código de verificación incorrecto.');
  }
}

void main() {
  group('RegisterBloc Tests', () {
    test('Register failure sets fieldErrors and errorMessage', () async {
      final mock = MockAuthRegister()..shouldSucceed = false;
      final bloc = RegisterBloc(mock);

      final success = await bloc.register(
        name: 'Test',
        username: 'testuser',
        email: 'test@example.com',
        password: 'password123',
      );

      expect(success, isFalse);
      expect(bloc.errorMessage, isNotNull);
      expect(
        bloc.fieldErrors['email'],
        'Este correo electrónico ya está registrado.',
      );
    });

    test('clearFieldError removes specified field error', () async {
      final mock = MockAuthRegister()..shouldSucceed = false;
      final bloc = RegisterBloc(mock);

      await bloc.register(
        name: 'Test',
        username: 'testuser',
        email: 'test@example.com',
        password: 'password123',
      );

      expect(bloc.fieldErrors.containsKey('email'), isTrue);

      bloc.clearFieldError('email');
      expect(bloc.fieldErrors.containsKey('email'), isFalse);
    });
  });

  group('RegisterScreen Widget Tests', () {
    testWidgets('Validation errors appear when submitting empty form',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RegisterScreen(),
        ),
      );

      final submitButton = find.text('Crear Cuenta');
      expect(submitButton, findsOneWidget);

      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('El nombre es obligatorio.'), findsOneWidget);
      expect(find.text('El nombre de usuario es obligatorio.'), findsOneWidget);
      expect(find.text('El correo electrónico es obligatorio.'), findsOneWidget);
      expect(find.text('La contraseña es obligatoria.'), findsOneWidget);
    });

    testWidgets('Validation error for invalid email format and short password',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RegisterScreen(),
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre y apellidos'),
        'Alex Martin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre de usuario'),
        'alexmartin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'alex.martin@email.com'),
        'invalid-email',
      );
      await tester.enterText(
        find.widgetWithText(TextField, '••••••••••'),
        '123',
      );

      final submitButton = find.text('Crear Cuenta');
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Introduce un correo electrónico válido.'), findsOneWidget);
      expect(
        find.text('La contraseña debe tener al menos 8 caracteres.'),
        findsOneWidget,
      );
    });
  });
}
