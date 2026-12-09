import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_password_reset_impl.dart';
import 'package:waygo/domain/adapters/password_reset.dart';
import 'package:waygo/domain/models/auth_session.dart';
import 'package:waygo/ui/controllers/password_reset_bloc.dart';
import 'package:waygo/ui/navigation/password_reset_route.dart';
import 'package:waygo/ui/screens/password_reset_screen.dart';

const resetLink = PasswordResetLink(uid: 'MQ', token: 'example-token');
const newPassword = 'ExamplePassword!2026';

class ResetSource implements PasswordReset {
  int requests = 0;
  int confirmations = 0;
  String? email;
  String? password;
  Object? failure;
  Completer<void>? pending;
  @override
  Future<void> requestLink(String email) async {
    requests++;
    this.email = email;
    await pending?.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> confirm({
    required String uid,
    required String token,
    required String newPassword,
  }) async {
    confirmations++;
    password = newPassword;
    await pending?.future;
    if (failure != null) throw failure!;
  }
}

void main() {
  test('POST request envía solo el correo, sin tokens de sesión', () async {
    final api = ApiPasswordResetImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((request) async {
        expect(request.url.path, '/api/auth/password-reset/request/');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'email': 'test@example.com'});
        expect(request.headers.containsKey('Authorization'), isFalse);
        return http.Response('{}', 200);
      }),
    );
    await api.requestLink('test@example.com');
  });

  test('POST confirm conserva la contraseña exactamente y no transmite a la URL del enlace', () async {
    final api = ApiPasswordResetImpl(
      baseUrl: Uri.parse('http://localhost:8080'),
      client: MockClient((request) async {
        expect(request.url.host, 'localhost');
        expect(request.url.path, '/api/auth/password-reset/confirm/');
        expect(request.url.query, isEmpty);
        expect(jsonDecode(request.body), {
          'uid': 'MQ',
          'token': 'example-token',
          'new_password': ' $newPassword ',
        });
        expect(request.headers.containsKey('Authorization'), isFalse);
        return http.Response('{}', 200);
      }),
    );
    await api.confirm(
      uid: 'MQ',
      token: 'example-token',
      newPassword: ' $newPassword ',
    );
  });

  for (final status in [400, 429, 500]) {
    test('HTTP $status nunca se interpreta como cambio correcto', () async {
      final api = ApiPasswordResetImpl(
        baseUrl: Uri.parse('http://localhost'),
        client: MockClient(
          (_) async => http.Response('<html>error interno</html>', status),
        ),
      );
      await expectLater(
        api.confirm(
          uid: 'MQ',
          token: 'example-token',
          newPassword: newPassword,
        ),
        throwsA(isA<PasswordResetException>()),
      );
    });
  }

  test('Errores de token y de contraseña del servidor se distinguen', () async {
    for (final error in [
      {
        'token': ['El enlace no es válido o ha caducado.'],
      },
      {
        'new_password': ['Esta contraseña es demasiado común.'],
      },
    ]) {
      final api = ApiPasswordResetImpl(
        baseUrl: Uri.parse('http://localhost'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(error),
            400,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      try {
        await api.confirm(
          uid: 'MQ',
          token: 'example-token',
          newPassword: newPassword,
        );
        fail('Debe fallar');
      } on PasswordResetException catch (failure) {
        expect(failure.invalidLink, error.containsKey('token'));
        if (error.containsKey('new_password')) {
          expect(failure.fieldErrors['new_password'], contains('común'));
        }
      }
    }
  });

  test('Fallo de red no revela excepciones internas', () async {
    final api = ApiPasswordResetImpl(
      baseUrl: Uri.parse('http://localhost'),
      client: MockClient(
        (_) async => throw http.ClientException('private details'),
      ),
    );
    await expectLater(
      api.requestLink('test@example.com'),
      throwsA(
        isA<PasswordResetException>().having(
          (e) => e.message,
          'message',
          isNot(contains('private details')),
        ),
      ),
    );
  });

  test('Valida antes de enviar y normaliza el correo', () async {
    final source = ResetSource();
    final bloc = PasswordResetBloc(source, restoreSession: () async => null);
    await bloc.request('not-an-email');
    expect(source.requests, 0);
    expect(bloc.fieldErrors, contains('email'));
    await bloc.request('  Test@Example.COM  ');
    expect(source.email, 'test@example.com');
    expect(bloc.linkSent, isTrue);
    await bloc.confirm(resetLink, '12345678', 'different');
    expect(
      bloc.fieldErrors.keys,
      containsAll(['new_password', 'confirmation']),
    );
    expect(source.confirmations, 0);
    bloc.dispose();
  });

  test(
    'Evita envíos duplicados y solo comprueba la sesión tras éxito',
    () async {
      final source = ResetSource()..pending = Completer<void>();
      var cleared = 0;
      final bloc = PasswordResetBloc(
        source,
        restoreSession: () async {
          cleared++;
          return null;
        },
      );
      final pending = bloc.confirm(resetLink, newPassword, newPassword);
      await bloc.confirm(resetLink, newPassword, newPassword);
      expect(source.confirmations, 1);
      expect(cleared, 0);
      source.pending!.complete();
      await pending;
      expect(cleared, 1);
      expect(bloc.completed, isTrue);
      await bloc.confirm(resetLink, newPassword, newPassword);
      expect(source.confirmations, 1);
      bloc.dispose();
    },
  );

  test('Un error conserva la sesión y permite reintentar', () async {
    final source = ResetSource()
      ..failure = const PasswordResetException('Sin conexión');
    var cleared = false;
    final bloc = PasswordResetBloc(
      source,
      restoreSession: () async {
        cleared = true;
        return null;
      },
    );
    await bloc.confirm(resetLink, newPassword, newPassword);
    expect(bloc.completed, isFalse);
    expect(cleared, isFalse);
    source.failure = null;
    await bloc.confirm(resetLink, newPassword, newPassword);
    expect(bloc.completed, isTrue);
    expect(cleared, isTrue);
    bloc.dispose();
  });

  test('Terminar una petición después de salir de la pantalla no notifica un bloc eliminado', () async {
    final source = ResetSource()..pending = Completer<void>();
    final bloc = PasswordResetBloc(source, restoreSession: () async => null);
    final pending = bloc.request('test@example.com');
    bloc.dispose();
    source.pending!.complete();
    await pending;
  });

  test('Enlaces incompletos y duplicados se rechazan; la ruta no conserva secretos', () {
    for (final route in [
      '/reset-password',
      '/reset-password?uid=MQ',
      '/reset-password?uid=MQ&uid=Mg&token=t',
      '/other?uid=MQ&token=t',
    ]) {
      expect(PasswordResetLink.fromRoute(route), isNull);
    }
    const route = '/reset-password?uid=MQ&token=example-token';
    expect(PasswordResetLink.fromRoute(route)?.token, 'example-token');
    expect(
      passwordResetRoute(route, Uri.parse('http://localhost'))?.settings.name,
      '/reset-password',
    );
  });

  testWidgets(
    'Correo: valida y muestra confirmación genérica sin afirmar que existe la cuenta',
    (tester) async {
      final source = ResetSource();
      await tester.pumpWidget(
        MaterialApp(
          home: PasswordResetScreen(
            baseUrl: Uri.parse('http://localhost'),
            source: source,
          ),
        ),
      );
      await tester.tap(find.text('Enviar correo'));
      await tester.pump();
      expect(source.requests, 0);
      expect(
        find.text('Introduce un correo electrónico válido.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'test@example.com');
      await tester.tap(find.text('Enviar correo'));
      await tester.pumpAndSettle();
      expect(find.text('Solicitud enviada'), findsOneWidget);
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();
      expect(find.text('Revisa tu correo'), findsOneWidget);
      expect(find.textContaining('Si existe una cuenta'), findsOneWidget);
      expect(find.text('Reenviar correo'), findsOneWidget);
      await tester.tap(find.text('Reenviar correo'));
      await tester.pumpAndSettle();
      expect(find.text('Solicitud enviada'), findsOneWidget);
      expect(source.requests, 2);
    },
  );

  testWidgets(
    'Confirmación: contraseña oculta, errores, éxito y vuelta al login',
    (tester) async {
      final source = ResetSource();
      var login = false;
      await tester.pumpWidget(
        MaterialApp(
          home: PasswordResetScreen(
            baseUrl: Uri.parse('http://localhost'),
            source: source,
            link: resetLink,
            confirmMode: true,
            restoreSession: () async => null,
            onLogin: () {
              login = true;
            },
          ),
        ),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).first).obscureText,
        isTrue,
      );
      await tester.tap(find.byTooltip('Mostrar contraseña').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).obscureText,
        isFalse,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );
      await tester.tap(find.byTooltip('Mostrar contraseña'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );
      await tester.tap(find.byTooltip('Ocultar contraseña').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).obscureText,
        isTrue,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );
      await tester.enterText(find.byType(TextField).first, newPassword);
      await tester.enterText(find.byType(TextField).last, newPassword);
      await tester.ensureVisible(find.text('Guardar nueva contraseña'));
      await tester.tap(find.text('Guardar nueva contraseña'));
      await tester.pumpAndSettle();
      expect(find.text('Contraseña actualizada'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Ir a iniciar sesión'));
      expect(login, isTrue);
    },
  );

  testWidgets('Con sesión iniciada conserva la sesión y permite continuar', (
    tester,
  ) async {
    const active = AuthSession(
      access: 'access',
      refresh: 'refresh',
      userId: 1,
      isGuest: false,
      loginMethod: 'password',
    );
    final source = ResetSource();
    AuthSession? continued;
    await tester.pumpWidget(
      MaterialApp(
        home: PasswordResetScreen(
          baseUrl: Uri.parse('http://localhost'),
          source: source,
          link: resetLink,
          confirmMode: true,
          restoreSession: () async => active,
          onContinue: (value) => continued = value,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, newPassword);
    await tester.enterText(find.byType(TextField).last, newPassword);
    await tester.ensureVisible(find.text('Guardar nueva contraseña'));
    await tester.tap(find.text('Guardar nueva contraseña'));
    await tester.pumpAndSettle();
    expect(find.text('Contraseña actualizada'), findsOneWidget);
    expect(find.text('Ir a iniciar sesión'), findsNothing);
    await tester.tap(find.text('Continuar'));
    expect(continued, same(active));
  });

  test(
    'Un fallo al comprobar la sesión no repite el cambio de contraseña',
    () async {
      final source = ResetSource();
      var attempts = 0;
      const active = AuthSession(
        access: 'access',
        refresh: 'refresh',
        userId: 1,
        isGuest: false,
        loginMethod: 'password',
      );
      final bloc = PasswordResetBloc(
        source,
        restoreSession: () async {
          if (attempts++ == 0) throw StateError('offline');
          return active;
        },
      );
      await bloc.confirm(resetLink, newPassword, newPassword);
      expect(bloc.completed, isTrue);
      expect(bloc.sessionCheckFailed, isTrue);
      await bloc.retrySession();
      expect(bloc.sessionCheckFailed, isFalse);
      expect(bloc.retainedSession, same(active));
      expect(source.confirmations, 1);
      bloc.dispose();
    },
  );

  testWidgets(
    'Un enlace inválido ofrece pedir otro y no permite cambiar la contraseña',
    (tester) async {
      final source = ResetSource();
      await tester.pumpWidget(
        MaterialApp(
          home: PasswordResetScreen(
            baseUrl: Uri.parse('http://localhost'),
            source: source,
            confirmMode: true,
          ),
        ),
      );
      expect(find.text('Solicitar otro enlace'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(source.confirmations, 0);
    },
  );
}
