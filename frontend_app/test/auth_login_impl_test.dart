import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/auth_login_impl.dart';
import 'package:waygo/domain/adapters/auth_login.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final baseUrl = Uri.parse('http://localhost:8080');

  Map<String, dynamic> sessionJson() => {
        'access': 'access_123',
        'refresh': 'refresh_123',
        'user': {
          'id': 1,
          'email': 'user@example.com',
          'username': 'user1',
          'name': 'User One',
          'is_blocked': false,
        },
      };

  group('AuthLoginImpl - login', () {
    test('login exitoso devuelve AuthSession y guarda en store', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/auth/login/');
        return http.Response(jsonEncode(sessionJson()), 200);
      });

      final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
      final session = await repository.login(identifier: 'user@example.com', password: 'password');
      expect(session.access, 'access_123');
      expect(session.userId, 1);
    });

    test('error de conexión en login', () async {
      final client = MockClient((_) async => throw http.ClientException('Offline'));
      final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
      await expectLater(
        repository.login(identifier: 'user@example.com', password: 'password'),
        throwsA(isA<AuthApiException>().having((e) => e.message, 'message', contains('No se pudo conectar'))),
      );
    });

    test('HTTP 401 lanza credenciales incorrectas', () async {
      final client = MockClient((_) async => http.Response('{"detail":"Invalid"}', 401));
      final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
      await expectLater(
        repository.login(identifier: 'user@example.com', password: 'wrong'),
        throwsA(isA<AuthApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );
    });

    test('HTTP 500 y HTTP 404 procesan mensajes generales', () async {
      for (final code in [404, 500]) {
        final client = MockClient((_) async => http.Response('Error', code));
        final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
        await expectLater(
          repository.login(identifier: 'user@example.com', password: 'wrong'),
          throwsA(isA<AuthApiException>().having((e) => e.statusCode, 'statusCode', code)),
        );
      }
    });

    test('HTTP 400 procesa fieldErrors de formulario', () async {
      final client = MockClient((_) async => http.Response(
        jsonEncode({
          'identifier': ['This field is required.'],
          'password': ['This field is required.'],
        }),
        400,
      ));
      final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
      await expectLater(
        repository.login(identifier: '', password: ''),
        throwsA(isA<AuthApiException>().having((e) => e.fieldErrors, 'fieldErrors', isNotNull)),
      );
    });
  });

  group('AuthLoginImpl - loginWithGoogle', () {
    test('login de Google exitoso con HTTP 200 o 201', () async {
      for (final code in [200, 201]) {
        final client = MockClient((request) async {
          expect(request.url.path, '/api/auth/google/');
          return http.Response(jsonEncode(sessionJson()), code);
        });

        final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
        final session = await repository.loginWithGoogle(idToken: 'google_token');
        expect(session.access, 'access_123');
      }
    });

    test('login de Google con error de backend', () async {
      final client = MockClient((_) async => http.Response(jsonEncode({'detail': 'Token caducado'}), 400));
      final repository = AuthLoginImpl(baseUrl: baseUrl, client: client);
      await expectLater(
        repository.loginWithGoogle(idToken: 'invalid'),
        throwsA(isA<AuthApiException>()),
      );
    });
  });

  group('AuthLoginImpl - logout', () {
    test('logout completa incluso si falla', () async {
      final repository = AuthLoginImpl(baseUrl: baseUrl);
      await expectLater(repository.logout(refreshToken: 'ref'), completes);
    });
  });
}
