import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waygo/data/repositories/api_place_reviews_impl.dart';
import 'package:waygo/data/repositories/session_store.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/models/review_draft.dart';
import 'package:waygo/domain/models/review_reaction.dart';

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

void main() {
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
