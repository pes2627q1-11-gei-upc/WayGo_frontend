import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/auth_register.dart';
import 'package:waygo/ui/controllers/register_bloc.dart';
import 'package:waygo/ui/screens/register_screen.dart';
import 'package:waygo/ui/widgets/email_verification_dialog.dart';

class MockAuthRegister implements AuthRegister {
  bool shouldSucceed = true;
  bool verifyShouldSucceed = true;
  bool resendShouldSucceed = true;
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
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    if (!verifyShouldSucceed) {
      throw apiExceptionToThrow ??
          const AuthApiException(
            'Código de verificación incorrecto o caducado.',
            statusCode: 400,
          );
    }
  }

  @override
  Future<void> resendCode({
    required String email,
  }) async {
    if (!resendShouldSucceed) {
      throw apiExceptionToThrow ??
          const AuthApiException(
            'No se pudo reenviar el código de verificación.',
            statusCode: 400,
          );
    }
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

    test('verifyEmail success returns true', () async {
      final mock = MockAuthRegister()..verifyShouldSucceed = true;
      final bloc = RegisterBloc(mock);

      final result = await bloc.verifyEmail(
        email: 'test@example.com',
        code: '123456',
      );

      expect(result, isTrue);
      expect(bloc.errorMessage, isNull);
    });

    test('verifyEmail failure sets errorMessage and returns false', () async {
      final mock = MockAuthRegister()..verifyShouldSucceed = false;
      final bloc = RegisterBloc(mock);

      final result = await bloc.verifyEmail(
        email: 'test@example.com',
        code: '000000',
      );

      expect(result, isFalse);
      expect(bloc.errorMessage, 'Código de verificación incorrecto o caducado.');
    });

    test('resendCode success returns true', () async {
      final mock = MockAuthRegister()..resendShouldSucceed = true;
      final bloc = RegisterBloc(mock);

      final result = await bloc.resendCode(email: 'test@example.com');
      expect(result, isTrue);
    });
  });

  group('EmailVerificationDialog Widget Tests', () {
    testWidgets('EmailVerificationDialog renders and triggers onVerify', (tester) async {
      bool verified = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                EmailVerificationDialog.show(
                  context,
                  email: 'test@domain.com',
                  onVerify: (code) async {
                    if (code == '123456') {
                      verified = true;
                      return true;
                    }
                    return false;
                  },
                  onResend: () async => true,
                );
              },
              child: const Text('Open Dialog'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Te enviamos un código a'), findsOneWidget);
      expect(find.text('test@domain.com'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();

      expect(verified, isTrue);
    });
  });

  group('RegisterScreen Widget Tests', () {
    testWidgets('Validation errors appear when submitting empty form', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));

      final submitButton = find.text('Crear Cuenta');
      expect(submitButton, findsOneWidget);

      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('El nombre es obligatorio.'), findsOneWidget);
      expect(find.text('El nombre de usuario es obligatorio.'), findsOneWidget);
      expect(
        find.text('El correo electrónico es obligatorio.'),
        findsOneWidget,
      );
      expect(find.text('La contraseña es obligatoria.'), findsOneWidget);
    });

    testWidgets(
      'Validation error for invalid email format and short password',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));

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

        expect(
          find.text('Introduce un correo electrónico válido.'),
          findsOneWidget,
        );
        expect(
          find.text('La contraseña debe tener al menos 8 caracteres.'),
          findsOneWidget,
        );
      },
    );
  });
}
