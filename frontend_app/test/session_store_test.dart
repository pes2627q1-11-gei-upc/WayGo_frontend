import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/data/repositories/auth_login_impl.dart';
import 'package:waygo/domain/models/auth_session.dart';

String jwt(int seconds) => 'x.${base64Url.encode(utf8.encode(jsonEncode({
  'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds,
})))}.x';
AuthSession pair(String access) => AuthSession(access: access, refresh: 'refresh',
  userId: 1, isGuest: false, loginMethod: 'password');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final url = Uri.parse('http://localhost');
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  for (final google in [false, true]) {
    test('persists successful login (Google: $google)', () async {
      final repo = AuthLoginImpl(baseUrl: url, client: MockClient((request) async {
        expect(request.url.path, google ? '/api/auth/google/' : '/api/auth/login/');
        return http.Response(jsonEncode(pair(jwt(3600)).toJson()), google ? 201 : 200);
      }));
      if (google) {
        await repo.loginWithGoogle(idToken: 'google-id');
      } else {
        await repo.login(identifier: 'user', password: 'password');
      }
      expect((await SessionStore().restore(url))?.refresh, 'refresh');
      await SessionStore.instance.clear();
    });
  }

  test('restores valid session without refresh', () async {
    final store = SessionStore(client: MockClient((_) async => throw StateError('unexpected request')));
    await store.save(pair(jwt(3600)));
    expect((await SessionStore().restore(url))?.userId, 1);
  });

  test('rotates once for concurrent requests and persists new pair', () async {
    var calls = 0;
    final store = SessionStore(client: MockClient((_) async {
      calls++;
      await Future<void>.delayed(Duration.zero);
      return http.Response(jsonEncode({'access': jwt(3600), 'refresh': 'rotated'}), 200);
    }));
    await store.save(pair(jwt(-1)));
    await Future.wait([store.access(url), store.access(url)]);
    expect(calls, 1);
    expect((await SessionStore().restore(url))?.refresh, 'rotated');
  });

  test('rejected refresh removes credentials', () async {
    final store = SessionStore(client: MockClient((_) async => http.Response('{}', 401)));
    await store.save(pair(jwt(-1)));
    expect(await store.restore(url), isNull);
    expect(await SessionStore().restore(url), isNull);
  });

  test('temporary failure keeps credentials for retry', () async {
    final store = SessionStore(client: MockClient((_) async => http.Response('{}', 503)));
    await store.save(pair(jwt(-1)));
    await expectLater(store.restore(url), throwsException);
    expect(store.session, isNull);
    final retry = SessionStore(client: MockClient((_) async =>
      http.Response(jsonEncode({'access': jwt(3600)}), 200)));
    expect(await retry.restore(url), isNotNull);
  });

  test('logout fences an in-flight refresh', () async {
    final response = Completer<http.Response>();
    final store = SessionStore(client: MockClient((request) =>
      request.url.path.endsWith('logout/') ? Future.value((() {
        expect(jsonDecode(request.body)['refresh'], 'new');
        return http.Response('', 204);
      })()) : response.future));
    await store.save(pair(jwt(-1)));
    final refreshing = store.access(url);
    final rejected = expectLater(refreshing, throwsA(isA<SessionRejected>()));
    final logout = store.logout(url, 'refresh', null);
    response.complete(http.Response(jsonEncode({'access': jwt(3600), 'refresh': 'new'}), 200));
    await rejected;
    await logout;
    expect(await SessionStore().restore(url), isNull);
  });

  test('logout elimina solo esta instalación antes de invalidar la sesión', () async {
    final requests = <String>[];
    var unregistered = false;
    final store = SessionStore(
      unregisterNotifications: () async { unregistered = true; },
      client: MockClient((request) async {
        requests.add(request.url.path);
        if (request.method == 'DELETE') {
          expect(request.headers['Authorization'], startsWith('Bearer '));
          expect(jsonDecode(request.body), {'fid': 'this-device'});
          return http.Response('', 204);
        }
        expect(unregistered, isTrue);
        return http.Response('', 204);
      }),
    );
    await store.save(pair(jwt(3600)));
    await store.rememberInstallation('this-device');
    await store.logout(url, 'refresh', null);
    expect(requests, ['/api/auth/fcm-installation/', '/api/auth/logout/']);
    expect(store.session, isNull);
    expect(store.acceptsNotificationOpen, isFalse);
    expect(await const FlutterSecureStorage().read(key: 'waygo.notifications.fid'), isNull);
  });

  test('logout corta Firebase y cierra sesión aunque falle la eliminación remota', () async {
    var unregistered = false;
    var revoked = false;
    final store = SessionStore(
      unregisterNotifications: () async { unregistered = true; },
      client: MockClient((request) async {
        if (request.method == 'DELETE') throw http.ClientException('offline');
        revoked = true;
        return http.Response('', 204);
      }),
    );
    await store.save(pair(jwt(3600)));
    await store.rememberInstallation('this-device');
    await store.logout(url, 'refresh', null);
    expect(unregistered, isTrue);
    expect(revoked, isTrue);
    expect(store.session, isNull);
    // Se conserva para reintentar la limpieza; nunca se borra el de otro móvil.
    expect(await const FlutterSecureStorage().read(key: 'waygo.notifications.fid'), 'this-device');
  });

  test('unrelated authorization error does not refresh or clear', () async {
    final store = SessionStore(client: MockClient((_) async => throw StateError('unexpected refresh')));
    await store.save(pair(jwt(3600)));
    final response = await store.authorized(url, 'old', (_) async => http.Response('{}', 403));
    expect(response.statusCode, 403);
    expect(store.session, isNotNull);
  });
}
