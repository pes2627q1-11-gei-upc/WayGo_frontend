import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/data/repositories/auth_login_impl.dart';
import 'package:waygo/domain/models/auth_session.dart';

String jwt(int seconds) =>
    'x.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds})))}.x';
AuthSession pair(String access) => AuthSession(
  access: access,
  refresh: 'refresh',
  userId: 1,
  isGuest: false,
  loginMethod: 'password',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final url = Uri.parse('http://localhost');
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  for (final google in [false, true]) {
    test('persists successful login (Google: $google)', () async {
      final repo = AuthLoginImpl(
        baseUrl: url,
        client: MockClient((request) async {
          expect(
            request.url.path,
            google ? '/api/auth/google/' : '/api/auth/login/',
          );
          return http.Response(
            jsonEncode(pair(jwt(3600)).toJson()),
            google ? 201 : 200,
          );
        }),
      );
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
    final store = SessionStore(
      client: MockClient((_) async => throw StateError('unexpected request')),
    );
    await store.save(pair(jwt(3600)));
    expect((await SessionStore().restore(url))?.userId, 1);
  });

  test('rotates once for concurrent requests and persists new pair', () async {
    var calls = 0;
    final store = SessionStore(
      client: MockClient((_) async {
        calls++;
        await Future<void>.delayed(Duration.zero);
        return http.Response(
          jsonEncode({'access': jwt(3600), 'refresh': 'rotated'}),
          200,
        );
      }),
    );
    await store.save(pair(jwt(-1)));
    await Future.wait([store.access(url), store.access(url)]);
    expect(calls, 1);
    expect((await SessionStore().restore(url))?.refresh, 'rotated');
  });

  test('rejected refresh removes credentials', () async {
    final store = SessionStore(
      client: MockClient((_) async => http.Response('{}', 401)),
    );
    await store.save(pair(jwt(-1)));
    expect(await store.restore(url), isNull);
    expect(await SessionStore().restore(url), isNull);
  });

  test('temporary failure keeps credentials for retry', () async {
    final store = SessionStore(
      client: MockClient((_) async => http.Response('{}', 503)),
    );
    await store.save(pair(jwt(-1)));
    await expectLater(store.restore(url), throwsException);
    expect(store.session, isNull);
    final retry = SessionStore(
      client: MockClient(
        (_) async => http.Response(jsonEncode({'access': jwt(3600)}), 200),
      ),
    );
    expect(await retry.restore(url), isNotNull);
  });

  test('logout fences an in-flight refresh', () async {
    final response = Completer<http.Response>();
    final store = SessionStore(
      client: MockClient(
        (request) => request.url.path.endsWith('logout/')
            ? Future.value(
                (() {
                  expect(jsonDecode(request.body)['refresh'], 'new');
                  return http.Response('', 204);
                })(),
              )
            : response.future,
      ),
    );
    await store.save(pair(jwt(-1)));
    final refreshing = store.access(url);
    final rejected = expectLater(refreshing, throwsA(isA<SessionRejected>()));
    final logout = store.logout(url, 'refresh', null);
    response.complete(
      http.Response(jsonEncode({'access': jwt(3600), 'refresh': 'new'}), 200),
    );
    await rejected;
    await logout;
    expect(await SessionStore().restore(url), isNull);
  });

  test(
    'logout elimina solo esta instalación antes de invalidar la sesión',
    () async {
      final requests = <String>[];
      var unregistered = false;
      final store = SessionStore(
        unregisterNotifications: () async {
          unregistered = true;
        },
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
      expect(
        await const FlutterSecureStorage().read(key: 'waygo.notifications.fid'),
        isNull,
      );
    },
  );

  test('logout corta Firebase y cierra sesión aunque falle la eliminación remota', () async {
    var unregistered = false;
    var revoked = false;
    final store = SessionStore(
      unregisterNotifications: () async {
        unregistered = true;
      },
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
    expect(
      await const FlutterSecureStorage().read(key: 'waygo.notifications.fid'),
      'this-device',
    );
  });

  test('ACCOUNT_BLOCKED marca la sesión y mantiene los tokens', () async {
    final access = jwt(3600);
    final store = SessionStore(
      client: MockClient(
        (_) async => throw StateError('unexpired token must not refresh'),
      ),
    );
    await store.save(pair(access));

    final response = await store.authorized(
      url,
      access,
      (_) async => http.Response(
        '{"code":"ACCOUNT_BLOCKED","detail":"Cuenta bloqueada"}',
        403,
      ),
      write: true,
    );
    expect(response.statusCode, 403);
    expect(store.session?.isBlocked, isTrue);
    expect(store.accountBlockedMessage, 'Cuenta bloqueada');
    expect(store.session?.access, access);
    expect(store.session?.refresh, 'refresh');
    final saved = jsonDecode(
      (await const FlutterSecureStorage().read(key: 'waygo.auth.session'))!,
    ) as Map<String, dynamic>;
    expect(AuthSession.fromJson(saved).isBlocked, isTrue);

    var writes = 0;
    final blockedWrite = await store.authorized(url, access, (_) async {
      writes++;
      return http.Response('', 204);
    }, write: true);
    expect(blockedWrite.statusCode, 403);
    expect(jsonDecode(blockedWrite.body)['code'], 'ACCOUNT_BLOCKED');
    expect(writes, 0);

    final query = await store.authorized(
      url,
      access,
      (_) async => http.Response('{}', 200),
    );
    expect(query.statusCode, 200);
    expect(store.session?.isBlocked, isTrue);
  });

  test('401 token_not_valid renueva el token sin cerrar la sesión', () async {
    final access = jwt(3600);
    final refreshed = jwt(7200);
    final store = SessionStore(
      client: MockClient((request) async {
        expect(request.url.path, '/api/auth/token/refresh/');
        expect(jsonDecode(request.body), {'refresh': 'refresh'});
        return http.Response(jsonEncode({'access': refreshed}), 200);
      }),
    );
    await store.save(pair(access));
    var calls = 0;
    final result = await store.authorized(url, access, (_) async {
      calls++;
      return calls == 1
          ? http.Response('{"code":"token_not_valid"}', 401)
          : http.Response('{}', 200);
    });
    expect(result.statusCode, 200);
    expect(calls, 2);
    expect(store.session?.access, refreshed);
    expect(store.session, isNotNull);
  });

  test('AuthSession lee is_blocked en la respuesta del login', () {
    final session = AuthSession.fromJson({
      'access': 'access',
      'refresh': 'refresh',
      'user': {'id': 5, 'is_guest': false, 'is_blocked': true},
    });
    expect(session.isBlocked, isTrue);
    expect(AuthSession.fromJson(session.toJson()).isBlocked, isTrue);
  });

  test('unrelated authorization error does not refresh or clear', () async {
    final store = SessionStore(
      client: MockClient((_) async => throw StateError('unexpected refresh')),
    );
    await store.save(pair(jwt(3600)));
    final response = await store.authorized(
      url,
      'old',
      (_) async => http.Response('{}', 403),
    );
    expect(response.statusCode, 403);
    expect(store.session, isNotNull);
    expect(store.session?.isBlocked, isFalse);
  });

  test('restore refresca is_blocked desde /api/auth/me/ si la cuenta ya fue desbloqueada', () async {
    final access = jwt(3600);
    final writer = SessionStore();
    await writer.save(
      AuthSession(
        access: access,
        refresh: 'refresh',
        userId: 1,
        isGuest: false,
        loginMethod: 'password',
        isBlocked: true,
      ),
    );

    var notifications = 0;
    bool? notifiedBlocked;
    final reader = SessionStore(
      client: MockClient((request) async {
        expect(request.url.path, '/api/auth/me/');
        expect(request.headers['Authorization'], 'Bearer $access');
        return http.Response(
          jsonEncode({'id': 1, 'is_guest': false, 'is_blocked': false}),
          200,
        );
      }),
    );
    reader.addListener(() {
      notifications++;
      notifiedBlocked = reader.session?.isBlocked;
    });

    final restored = await reader.restore(url);
    expect(restored?.isBlocked, isFalse);
    expect(reader.isBlocked, isFalse);
    expect(notifications, 1);
    expect(notifiedBlocked, isFalse);

    final saved = jsonDecode(
      (await const FlutterSecureStorage().read(key: 'waygo.auth.session'))!,
    ) as Map<String, dynamic>;
    expect(AuthSession.fromJson(saved).isBlocked, isFalse);
  });

  test('beginGuestSession permite peticiones de invitado tras cerrar sesión', () async {
    final store = SessionStore(
      unregisterNotifications: () async {},
      client: MockClient((_) async => http.Response('', 204)),
    );
    await store.save(pair(jwt(3600)));
    await store.logout(url, 'refresh', null);

    await expectLater(
      store.authorized(url, 'guest-jwt', (_) async => http.Response('{}', 200)),
      throwsA(isA<SessionRejected>()),
    );

    store.beginGuestSession();
    final response = await store.authorized(
      url,
      'guest-jwt',
      (token) async {
        expect(token, 'guest-jwt');
        return http.Response('{}', 200);
      },
    );
    expect(response.statusCode, 200);
  });
}
