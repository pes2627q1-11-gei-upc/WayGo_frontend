import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/auth_register_impl.dart';
import 'package:waygo/domain/adapters/auth_register.dart';

void main() {
  final baseUrl = Uri.parse('http://localhost:8080');

  group('AuthRegisterImpl - registerUser', () {
    test('registro exitoso con respuesta HTTP 200 o 201', () async {
      for (final code in [200, 201]) {
        final client = MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/auth/register/');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['name'], 'Juan');
          expect(body['username'], 'juan');
          expect(body['email'], 'juan@example.com');
          expect(body['password'], 'secret123');
          return http.Response('{"message":"Registrado"}', code);
        });

        final repository = AuthRegisterImpl(baseUrl: baseUrl);
        await runZonedWithClient(() async {
          await repository.registerUser(
            name: 'Juan',
            username: 'juan',
            email: 'juan@example.com',
            password: 'secret123',
          );
        }, client);
      }
    });

    test('error de conexión lanza AuthApiException', () async {
      final client = MockClient((request) async {
        throw http.ClientException('Network error');
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.registerUser(
            name: 'Juan',
            username: 'juan',
            email: 'juan@example.com',
            password: 'secret123',
          ),
          client,
        ),
        throwsA(isA<AuthApiException>().having(
          (e) => e.message,
          'message',
          contains('No se pudo conectar'),
        )),
      );
    });

    test('HTTP 500 lanza error interno del servidor', () async {
      final client = MockClient((request) async {
        return http.Response('Server error', 500);
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.registerUser(
            name: 'Juan',
            username: 'juan',
            email: 'juan@example.com',
            password: 'secret123',
          ),
          client,
        ),
        throwsA(isA<AuthApiException>().having(
          (e) => e.statusCode,
          'statusCode',
          500,
        )),
      );
    });

    test('HTTP 404 lanza ruta no encontrada', () async {
      final client = MockClient((request) async {
        return http.Response('Not found', 404);
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.registerUser(
            name: 'Juan',
            username: 'juan',
            email: 'juan@example.com',
            password: 'secret123',
          ),
          client,
        ),
        throwsA(isA<AuthApiException>().having(
          (e) => e.statusCode,
          'statusCode',
          404,
        )),
      );
    });

    test('HTTP 400 procesa errores de campos traducidos (email y username existentes)', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'email': ['user with this email address already exists.'],
            'username': ['user with that username already exists.'],
          }),
          400,
        );
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.registerUser(
            name: 'Juan',
            username: 'juan',
            email: 'juan@example.com',
            password: 'secret123',
          ),
          client,
        ),
        throwsA(isA<AuthApiException>().having(
          (e) => e.fieldErrors,
          'fieldErrors',
          containsPair('email', 'Este correo electrónico ya está registrado.'),
        )),
      );
    });

    test('HTTP 400 procesa detail y non_field_errors', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Error general de registro'}),
          400,
        );
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.registerUser(
            name: 'Juan',
            username: 'juan',
            email: 'juan@example.com',
            password: 'secret123',
          ),
          client,
        ),
        throwsA(isA<AuthApiException>().having(
          (e) => e.message,
          'message',
          'Error general de registro',
        )),
      );
    });
  });

  group('AuthRegisterImpl - verifyEmail', () {
    test('verificación exitosa con HTTP 200', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/auth/verify-email/');
        final body = jsonEncode(request.body);
        expect(body, contains('juan@example.com'));
        return http.Response('{"status":"verified"}', 200);
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await runZonedWithClient(() async {
        await repository.verifyEmail(email: 'juan@example.com', code: '123456');
      }, client);
    });

    test('error de verificación HTTP 400', () async {
      final client = MockClient((request) async {
        return http.Response(jsonEncode({'detail': 'Código inválido'}), 400);
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.verifyEmail(email: 'juan@example.com', code: '000000'),
          client,
        ),
        throwsA(isA<AuthApiException>()),
      );
    });
  });

  group('AuthRegisterImpl - resendCode', () {
    test('reenvío exitoso con HTTP 200', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/auth/resend-code/');
        return http.Response('{"status":"sent"}', 200);
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await runZonedWithClient(() async {
        await repository.resendCode(email: 'juan@example.com');
      }, client);
    });

    test('error de reenvío de código', () async {
      final client = MockClient((request) async {
        return http.Response('Error de servicio', 500);
      });

      final repository = AuthRegisterImpl(baseUrl: baseUrl);
      await expectLater(
        runZonedWithClient(
          () => repository.resendCode(email: 'juan@example.com'),
          client,
        ),
        throwsA(isA<AuthApiException>()),
      );
    });
  });
}

Future<T> runZonedWithClient<T>(Future<T> Function() body, http.Client client) {
  return http.runWithClient(body, () => client);
}
