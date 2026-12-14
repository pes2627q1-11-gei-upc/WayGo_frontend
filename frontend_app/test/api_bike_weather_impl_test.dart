import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/data/repositories/api_bike_weather_impl.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/models/auth_session.dart';
import 'package:waygo/domain/models/bike_suitability.dart';
import 'package:waygo/ui/controllers/app_language.dart';

Map<String, dynamic> suitabilityJson(int level) => {
  'suitability': level,
  'suitabilityDescription': 'Precaució amb la pluja',
  'reasons': ['Pluja intensa', 'Vent fort'],
};

http.Response jsonResponse(Object? value) =>
    http.Response.bytes(utf8.encode(jsonEncode(value)), 200);

String token(int seconds) =>
    'x.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds})))}.x';

class TrackingClient extends MockClient {
  TrackingClient(super.handler);
  bool closed = false;

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final base = Uri.parse('https://waygo.example/old?other=value#old');
  final position = LatLng(41.387437, 2.168650);

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  ApiBikeWeatherImpl api(
    Future<http.Response> Function(http.Request) handler, {
    String? accessToken = 'test-token',
    Duration timeout = const Duration(seconds: 20),
    SessionStore? session,
  }) => ApiBikeWeatherImpl(
    baseUrl: base,
    accessToken: accessToken,
    client: MockClient(handler),
    sessionStore: session ?? SessionStore(),
    timeout: timeout,
  );

  for (final level in BikeSuitabilityLevel.values) {
    test(
      'consulta el nivel ${level.index} con el contrato real y token',
      () async {
        final repository = api((request) async {
          expect(request.method, 'GET');
          expect(request.url.scheme, 'https');
          expect(request.url.host, 'waygo.example');
          expect(request.url.path, '/api/v1/weather/suitability/');
          expect(request.url.queryParameters, {
            'lat': position.latitude.toString(),
            'lon': position.longitude.toString(),
          });
          expect(request.url.fragment, isEmpty);
          expect(request.headers['Authorization'], 'Bearer test-token');
          expect(request.headers['Accept'], 'application/json');
          expect(request.body, isEmpty);
          return http.Response.bytes(
            utf8.encode(jsonEncode(suitabilityJson(level.index))),
            200,
          );
        });
        final result = await repository.getSuitability(position);
        expect(result.level, level);
        expect(result.description, 'Precaució amb la pluja');
        expect(result.reasons, ['Pluja intensa', 'Vent fort']);
        expect(() => result.reasons.add('otro'), throwsUnsupportedError);
      },
    );
  }

  test('admite una respuesta válida sin motivos', () async {
    final repository = api(
      (_) async => jsonResponse({...suitabilityJson(2), 'reasons': []}),
    );
    expect((await repository.getSuitability(position)).reasons, isEmpty);
  });

  final malformed = <Object?>[
    null,
    [],
    {},
    {...suitabilityJson(1), 'suitability': -1},
    {...suitabilityJson(1), 'suitability': 3},
    {...suitabilityJson(1), 'suitability': 1.0},
    {...suitabilityJson(1), 'suitability': '1'},
    {...suitabilityJson(1), 'suitabilityDescription': null},
    {...suitabilityJson(1), 'suitabilityDescription': '  '},
    {...suitabilityJson(1), 'reasons': null},
    {
      ...suitabilityJson(1),
      'reasons': ['lluvia', 1],
    },
  ];
  test('no convierte respuestas inválidas en buenas condiciones', () async {
    for (final value in malformed) {
      final repository = api((_) async => jsonResponse(value));
      await expectLater(
        repository.getSuitability(position),
        throwsFormatException,
      );
    }
    final invalidJson = api((_) async => http.Response('not json', 200));
    await expectLater(
      invalidJson.getSuitability(position),
      throwsFormatException,
    );
  });

  test(
    'propaga errores HTTP sin inventar un resultado meteorológico',
    () async {
      for (final status in [400, 401, 403, 429, 500, 503]) {
        final repository = api((_) async => http.Response('{}', status));
        await expectLater(
          repository.getSuitability(position),
          throwsStateError,
        );
      }
    },
  );

  test('no envía peticiones sin un token de WayGo', () async {
    for (final accessToken in [null, '']) {
      var calls = 0;
      final repository = api((_) async {
        calls++;
        return http.Response('{}', 200);
      }, accessToken: accessToken);
      await expectLater(
        repository.getSuitability(position),
        throwsA(isA<SessionRejected>()),
      );
      expect(calls, 0);
    }
  });

  test('propaga fallos de red y limita la espera', () async {
    final offline = api((_) async => throw http.ClientException('offline'));
    await expectLater(
      offline.getSuitability(position),
      throwsA(isA<http.ClientException>()),
    );
    final response = Completer<http.Response>();
    final slow = api((_) => response.future, timeout: Duration.zero);
    await expectLater(
      slow.getSuitability(position),
      throwsA(isA<TimeoutException>()),
    );
    response.complete(jsonResponse(suitabilityJson(2)));
  });

  test('reutiliza SessionStore y reintenta con el token renovado', () async {
    final oldToken = token(3600);
    final newToken = token(7200);
    var refreshCalls = 0;
    var weatherCalls = 0;
    final session = SessionStore(
      client: MockClient((request) async {
        refreshCalls++;
        expect(request.url.path, '/api/auth/token/refresh/');
        expect(jsonDecode(request.body), {'refresh': 'refresh-token'});
        return http.Response(jsonEncode({'access': newToken}), 200);
      }),
    );
    await session.save(
      AuthSession(
        access: oldToken,
        refresh: 'refresh-token',
        userId: 1,
        isGuest: false,
        loginMethod: 'password',
      ),
    );
    final repository = api((request) async {
      weatherCalls++;
      if (weatherCalls == 1) {
        expect(request.headers['Authorization'], 'Bearer $oldToken');
        return http.Response(jsonEncode({'code': 'token_not_valid'}), 401);
      }
      expect(request.headers['Authorization'], 'Bearer $newToken');
      return jsonResponse(suitabilityJson(2));
    }, session: session);
    expect(
      (await repository.getSuitability(position)).level,
      BikeSuitabilityLevel.goodConditions,
    );
    expect(refreshCalls, 1);
    expect(weatherCalls, 2);
    expect(session.session?.access, newToken);
  });

  test(
    'el repositorio no cierra un cliente HTTP que pertenece a la pantalla',
    () {
      final client = TrackingClient((_) async => http.Response('{}', 200));
      final repository = ApiBikeWeatherImpl(baseUrl: base, client: client);
      repository.dispose();
      expect(client.closed, isFalse);
      client.close();
    },
  );

  test('envía Accept-Language con el idioma activo de la app', () async {
    await AppLanguage.instance.select('en');
    addTearDown(() => AppLanguage.instance.select('es'));

    final repository = api((request) async {
      expect(request.headers['Accept-Language'], 'en');
      return jsonResponse(suitabilityJson(2));
    });

    final result = await repository.getSuitability(position);
    expect(result.level, BikeSuitabilityLevel.goodConditions);
  });
}
