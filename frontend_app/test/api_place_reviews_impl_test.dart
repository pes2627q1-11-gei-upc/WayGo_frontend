import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_place_reviews_impl.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/models/review_draft.dart';
import 'package:waygo/domain/models/review_reaction.dart';
import 'package:waygo/domain/models/review_report.dart';
import 'package:waygo/domain/models/auth_session.dart';

Map<String, dynamic> review(int id, String username, int rating) => {
  'id': id,
  'point_id': 'bicing_2',
  'username': username,
  'date': '2026-12-02T10:00:00Z',
  'rating': rating,
  'comment': 'Molt bé',
  'likes_count': 2,
  'dislikes_count': 1,
  'my_reaction': username == 'other' ? 'like' : null,
};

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
  final base = Uri.parse('http://localhost:8080');
  const draft = ReviewDraft(
    placeId: 'bicing_2',
    placeKind: PlaceKind.bikeStation,
    rating: 4,
    comment: '',
  );

  test('elimina una reseña con DELETE autenticado y respuesta 204', () async {
    final api = ApiPlaceReviewsImpl(
      baseUrl: base,
      accessToken: 'test-token',
      sessionStore: SessionStore(),
      client: MockClient((req) async {
        expect(req.method, 'DELETE');
        expect(req.url.path, '/api/v1/reviews/1/delete/');
        expect(req.headers['Authorization'], 'Bearer test-token');
        expect(req.body, isEmpty);
        return http.Response('', 204);
      }),
    );
    await api.delete('1');
  });

  test(
    'consulta pública e identifica las reseñas propias por el perfil',
    () async {
      final api = ApiPlaceReviewsImpl(
        baseUrl: base,
        accessToken: 'test-token',
        sessionStore: SessionStore(),
        client: MockClient((req) async {
          if (req.url.path == '/api/auth/profile/') {
            expect(req.headers['Authorization'], 'Bearer test-token');
            return http.Response(jsonEncode({'username': 'yanick'}), 200);
          }
          expect(req.url.path, '/api/v1/reviews/bicing_2/');
          expect(req.headers['Authorization'], 'Bearer test-token');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([review(1, 'yanick', 5), review(2, 'other', 3)]),
            ),
            200,
          );
        }),
      );
      final result = await api.list('bicing_2');
      expect(result.map((r) => r.isOwn), [true, false]);
      expect(result.first.comment, 'Molt bé');
      expect(result.first.id, '1');
      expect(result.last.reactions.likes, 2);
      expect(result.last.reactions.dislikes, 1);
      expect(result.last.reactions.reaction, ReviewReaction.like);
    },
  );

  test('añade, cambia y retira reacciones con el contrato real', () async {
    var calls = 0;
    final api = ApiPlaceReviewsImpl(
      baseUrl: base,
      accessToken: 'test-token',
      sessionStore: SessionStore(),
      client: MockClient((req) async {
        expect(req.url.path, '/api/v1/reviews/2/reaction/');
        expect(req.headers['Authorization'], 'Bearer test-token');
        final expected = ['like', 'dislike', null][calls++];
        expect(req.method, expected == null ? 'DELETE' : 'POST');
        if (expected != null) {
          expect(jsonDecode(req.body), {'kind': expected});
        } else {
          expect(req.body, isEmpty);
        }
        return http.Response(
          jsonEncode({
            'review_id': 2,
            'reaction': expected,
            'likes_count': expected == 'like' ? 3 : 2,
            'dislikes_count': expected == 'dislike' ? 2 : 1,
          }),
          200,
        );
      }),
    );
    expect((await api.react('2', ReviewReaction.like)).likes, 3);
    expect((await api.react('2', ReviewReaction.dislike)).dislikes, 2);
    expect((await api.react('2', null)).reaction, isNull);
    expect(calls, 3);
  });

  test('publica y modifica usando el contrato real con token', () async {
    var calls = 0;
    final api = ApiPlaceReviewsImpl(
      baseUrl: base,
      accessToken: 'test-token',
      sessionStore: SessionStore(),
      client: MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer test-token');
        if (calls++ == 0) {
          expect(req.method, 'POST');
          expect(req.url.path, '/api/v1/reviews/');
          expect(jsonDecode(req.body), {
            'point_id': 'bicing_2',
            'rating': 4,
            'comment': '',
          });
          return http.Response('{}', 201);
        }
        expect(req.method, 'PATCH');
        expect(req.url.path, '/api/v1/reviews/1/edit/');
        expect(jsonDecode(req.body), {'rating': 4, 'comment': ''});
        return http.Response('{}', 200);
      }),
    );
    await api.publish(draft);
    await api.update('1', draft);
    expect(calls, 2);
  });

  test('un invitado puede consultar, pero no publicar', () async {
    var calls = 0;
    final api = ApiPlaceReviewsImpl(
      baseUrl: base,
      client: MockClient((req) async {
        calls++;
        return http.Response.bytes(
          utf8.encode(jsonEncode([review(1, 'other', 3)])),
          200,
        );
      }),
    );
    expect((await api.list('bicing_2')).single.isOwn, isFalse);
    await expectLater(api.publish(draft), throwsA(isA<SessionRejected>()));
    await expectLater(api.delete('1'), throwsA(isA<SessionRejected>()));
    await expectLater(
      api.react('1', ReviewReaction.like),
      throwsA(isA<SessionRejected>()),
    );
    expect(calls, 1);
  });

  test(
    'envía los cinco códigos de motivo y descripción de hasta 1000 caracteres',
    () async {
      final longDescription = List.filled(1000, 'x').join();
      for (final (index, reason) in ReviewReportReason.values.indexed) {
        final token = validJwt();
        final session = SessionStore(
          client: MockClient(
            (_) async => throw StateError('unexpired token must not refresh'),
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
        final description = index == 0 ? null : longDescription;
        final api = ApiPlaceReviewsImpl(
          baseUrl: base,
          accessToken: token,
          sessionStore: session,
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.path, '/api/v1/reviews/reports/');
            expect(request.headers['Authorization'], 'Bearer $token');
            expect(jsonDecode(request.body), {
              'review': 123,
              'reason': reason.apiCode,
              'description': description ?? '',
            });
            return http.Response('', 201);
          }),
        );
        expect(
          await api.create(
            ReviewReportDraft(
              reviewId: 123,
              reason: reason,
              description: description,
            ),
          ),
          ReviewReportResult.sent,
        );
        expect(session.isBlocked, isFalse);
      }
    },
  );

  test('interpreta los códigos HTTP del contrato de denuncia', () async {
    final token = validJwt();
    final session = SessionStore(
      client: MockClient(
        (_) async => throw StateError('unexpired token must not refresh'),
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
    var calls = 0;
    final api = ApiPlaceReviewsImpl(
      baseUrl: base,
      accessToken: token,
      sessionStore: session,
      client: MockClient((request) async {
        calls++;
        expect(request.url.path, '/api/v1/reviews/reports/');
        return switch (calls) {
          1 => http.Response('{"review":["invalid"]}', 400),
          2 => http.Response('{"detail":"invalid token"}', 401),
          3 => http.Response('{"code":"PERMISSION_DENIED"}', 403),
          4 => http.Response('{"code":"DUPLICATE_REPORT"}', 409),
          5 => http.Response(
            '{"code":"ACCOUNT_BLOCKED","detail":"blocked"}',
            403,
          ),
          _ => http.Response('', 201),
        };
      }),
    );
    final report = ReviewReportDraft(
      reviewId: 123,
      reason: ReviewReportReason.other,
    );
    expect(await api.create(report), ReviewReportResult.validationError);
    expect(await api.create(report), ReviewReportResult.unauthenticated);
    expect(await api.create(report), ReviewReportResult.forbidden);
    expect(await api.create(report), ReviewReportResult.duplicate);
    expect(await api.create(report), ReviewReportResult.accountBlocked);
    expect(session.isBlocked, isTrue);
    expect(session.session?.access, token);
    expect(session.session?.refresh, 'refresh-token');
    expect(await api.create(report), ReviewReportResult.accountBlocked);
    expect(calls, 5);
  });

  test('rechaza errores y respuestas que no corresponden al punto', () async {
    final invalid = ApiPlaceReviewsImpl(
      baseUrl: base,
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode([
              {...review(1, 'other', 3), 'point_id': 'otro'},
            ]),
          ),
          200,
        ),
      ),
    );
    await expectLater(invalid.list('bicing_2'), throwsFormatException);
    final unavailable = ApiPlaceReviewsImpl(
      baseUrl: base,
      accessToken: 'test-token',
      sessionStore: SessionStore(),
      client: MockClient((_) async => http.Response('{}', 500)),
    );
    await expectLater(unavailable.list('bicing_2'), throwsStateError);
    await expectLater(unavailable.publish(draft), throwsStateError);
    await expectLater(unavailable.update('1', draft), throwsStateError);
    await expectLater(unavailable.delete('1'), throwsStateError);
    await expectLater(unavailable.react('1', null), throwsStateError);
  });
}
