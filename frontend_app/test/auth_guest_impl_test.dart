import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/auth_guest_impl.dart';

void main() {
  final baseUrl = Uri.parse('http://localhost:8080');

  test('createGuestSession exitoso devuelve token de acceso', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/auth/guest-session/');
      return http.Response(jsonEncode({'access': 'guest_token_123'}), 201);
    });

    final authGuest = AuthGuestImpl(baseUrl: baseUrl);
    final token = await http.runWithClient(
      () => authGuest.createGuestSession(),
      () => client,
    );
    expect(token, 'guest_token_123');
  });

  test('createGuestSession lanza excepción si statusCode != 201', () async {
    final client = MockClient((_) async => http.Response('Error', 500));
    final authGuest = AuthGuestImpl(baseUrl: baseUrl);
    await expectLater(
      http.runWithClient(() => authGuest.createGuestSession(), () => client),
      throwsA(isA<Exception>()),
    );
  });

  test('createGuestSession lanza excepción si el json no es válido o falta token', () async {
    final client = MockClient((_) async => http.Response('{"other":"val"}', 201));
    final authGuest = AuthGuestImpl(baseUrl: baseUrl);
    await expectLater(
      http.runWithClient(() => authGuest.createGuestSession(), () => client),
      throwsA(isA<FormatException>()),
    );
  });
}
