import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/data/repositories/user_info_impl.dart';
import 'package:waygo/domain/models/auth_session.dart';

String validJwt() {
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
          }),
        ),
      )
      .replaceAll('=', '');
  return 'header.$payload.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final baseUrl = Uri.parse('https://waygo.test');

  test('el perfil devuelve y persiste is_blocked sin cerrar sesión', () async {
    final token = validJwt();
    final session = SessionStore(
      client: MockClient(
        (_) async => throw StateError('token should be valid'),
      ),
    );
    await session.save(
      AuthSession(
        access: token,
        refresh: 'refresh-token',
        userId: 7,
        isGuest: false,
        loginMethod: 'google',
      ),
    );
    final api = UserInfoImpl(
      baseUrl: baseUrl,
      sessionStore: session,
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/auth/profile/');
        expect(request.headers['Authorization'], 'Bearer $token');
        return http.Response(
          jsonEncode({
            'email': 'user@waygo.test',
            'name': 'User',
            'username': 'waygo-user',
            'language': 'es',
            'language_display': 'Español',
            'is_blocked': true,
          }),
          200,
        );
      }),
    );

    final profile = await api.getProfile(token);
    expect(profile.isBlocked, isTrue);
    expect(session.isBlocked, isTrue);
    expect(session.session?.access, token);
    expect(session.session?.refresh, 'refresh-token');
  });

  test('bloqueo local impide modificar perfil y mantiene sesión', () async {
    final token = validJwt();
    final session = SessionStore(
      client: MockClient(
        (_) async => throw StateError('token should be valid'),
      ),
    );
    await session.save(
      AuthSession(
        access: token,
        refresh: 'refresh-token',
        userId: 7,
        isGuest: false,
        loginMethod: 'password',
        isBlocked: true,
      ),
    );
    var calls = 0;
    final api = UserInfoImpl(
      baseUrl: baseUrl,
      sessionStore: session,
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      api.updateProfile(token, 'Changed', null),
      throwsA(isA<Exception>()),
    );
    expect(calls, 0);
    expect(session.session?.isBlocked, isTrue);
    expect(session.session?.access, token);
    expect(session.session?.refresh, 'refresh-token');
  });

  test('updateProfile envía el idioma en PATCH /api/auth/profile/', () async {
    final token = validJwt();
    final session = SessionStore(
      client: MockClient(
        (_) async => throw StateError('token should be valid'),
      ),
    );
    await session.save(
      AuthSession(
        access: token,
        refresh: 'refresh-token',
        userId: 7,
        isGuest: false,
        loginMethod: 'password',
      ),
    );
    final api = UserInfoImpl(
      baseUrl: baseUrl,
      sessionStore: session,
      client: MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/auth/profile/');
        expect(request.headers['Authorization'], 'Bearer $token');
        expect(jsonDecode(request.body), {'language': 'en'});
        return http.Response(
          jsonEncode({
            'email': 'user@waygo.test',
            'name': 'User',
            'username': 'waygo-user',
            'language': 'en',
            'language_display': 'English',
            'is_blocked': false,
          }),
          200,
        );
      }),
    );

    final updated = await api.updateProfile(token, null, null, language: 'en');
    expect(updated.language, 'en');
    expect(updated.languageDisplay, 'English');
  });
}
