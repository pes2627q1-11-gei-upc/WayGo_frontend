import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/place_reviews.dart';
import '../../domain/adapters/review_reporter.dart';
import '../../domain/adapters/account_blocked.dart';
import '../../domain/models/place_review.dart';
import '../../domain/models/review_draft.dart';
import '../../domain/models/review_reaction.dart';
import '../../domain/models/review_report.dart';
import 'session_store.dart';

class ApiPlaceReviewsImpl implements PlaceReviews, ReviewReporter {
  ApiPlaceReviewsImpl({
    required this.baseUrl,
    this.accessToken,
    http.Client? client,
    SessionStore? sessionStore,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _session = sessionStore ?? SessionStore.instance;

  final Uri baseUrl;
  final String? accessToken;
  final http.Client _client;
  final bool _ownsClient;
  final SessionStore _session;

  @override
  bool get isDemo => false;

  Uri _uri(List<String> segments) => baseUrl.replace(
    pathSegments: ['api', 'v1', 'reviews', ...segments, ''],
    query: null,
    fragment: null,
  );

  Future<http.Response> _request(
    String method,
    Uri url, {
    Map<String, dynamic>? body,
    bool authenticated = false,
  }) async {
    Future<http.Response> send(String? token) async {
      final request = http.Request(method, url)
        ..headers.addAll({
          'Accept': 'application/json',
          if (body != null) 'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });
      if (body != null) request.body = jsonEncode(body);
      return http.Response.fromStream(await _client.send(request));
    }

    if (authenticated) {
      if (accessToken?.isNotEmpty != true) throw SessionRejected();
      return _session
          .authorized(baseUrl, accessToken!, send, write: method != 'GET')
          .timeout(const Duration(seconds: 20));
    }
    return send(null).timeout(const Duration(seconds: 20));
  }

  Object? _json(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes));

  Future<String?> _username() async {
    if (accessToken?.isNotEmpty != true) return null;
    final response = await _request(
      'GET',
      baseUrl.resolve('/api/auth/profile/'),
      authenticated: true,
    );
    if (response.statusCode != 200) throw StateError('Profile unavailable');
    final value = _json(response);
    if (value is! Map || value['username'] is! String) {
      throw const FormatException();
    }
    if (value['is_blocked'] is bool) {
      await _session.updateBlocked(value['is_blocked'] as bool);
    }
    return value['username'] as String;
  }

  @override
  Future<List<PlaceReview>> list(String pointId) async {
    final response = await _request(
      'GET',
      _uri([pointId]),
      authenticated: accessToken?.isNotEmpty == true,
    );
    if (response.statusCode != 200) throw StateError('Reviews unavailable');
    final data = _json(response);
    if (data is! List) throw const FormatException('Invalid review list');
    final username = await _username();
    return List<PlaceReview>.unmodifiable(
      data.map((row) {
        if (row is! Map ||
            row['id'] is! int ||
            row['point_id'] != pointId ||
            row['username'] is! String ||
            row['date'] is! String ||
            row['rating'] is! int ||
            row['rating'] < 1 ||
            row['rating'] > 5 ||
            (row['comment'] != null && row['comment'] is! String)) {
          throw const FormatException('Invalid review');
        }
        return PlaceReview(
          id: row['id'].toString(),
          author: row['username'] as String,
          rating: row['rating'] as int,
          comment: row['comment'] as String? ?? '',
          createdAt: DateTime.parse(row['date'] as String).toLocal(),
          isOwn: username != null && username == row['username'],
          reactions: _reactionState(row, 'my_reaction'),
        );
      }),
    );
  }

  ReviewReactionState _reactionState(Map row, String reactionKey) {
    final likes = row['likes_count'];
    final dislikes = row['dislikes_count'];
    final reaction = row[reactionKey];
    if (likes is! int ||
        likes < 0 ||
        dislikes is! int ||
        dislikes < 0 ||
        !row.containsKey(reactionKey) ||
        (reaction != null && reaction != 'like' && reaction != 'dislike')) {
      throw const FormatException('Invalid reaction state');
    }
    return ReviewReactionState(
      likes: likes,
      dislikes: dislikes,
      reaction: reaction == null
          ? null
          : ReviewReaction.values.byName(reaction as String),
    );
  }

  @override
  Future<ReviewReactionState> react(
    String reviewId,
    ReviewReaction? reaction,
  ) async {
    final response = await _request(
      reaction == null ? 'DELETE' : 'POST',
      _uri([reviewId, 'reaction']),
      authenticated: true,
      body: reaction == null ? null : {'kind': reaction.name},
    );
    if (response.statusCode != 200) throw StateError('Reaction unavailable');
    final value = _json(response);
    if (value is! Map || value['review_id']?.toString() != reviewId) {
      throw const FormatException('Invalid reaction review');
    }
    final state = _reactionState(value, 'reaction');
    if (state.reaction != reaction) {
      throw const FormatException('Invalid reaction');
    }
    return state;
  }

  @override
  Future<void> publish(ReviewDraft draft) async {
    final response = await _request(
      'POST',
      _uri([]),
      authenticated: true,
      body: {
        'point_id': draft.placeId,
        'rating': draft.rating,
        'comment': draft.comment,
      },
    );
    if (response.statusCode != 201) throw StateError('Review not created');
  }

  @override
  Future<void> update(String reviewId, ReviewDraft draft) async {
    final response = await _request(
      'PATCH',
      _uri([reviewId, 'edit']),
      authenticated: true,
      body: {'rating': draft.rating, 'comment': draft.comment},
    );
    if (response.statusCode != 200) throw StateError('Review not updated');
  }

  @override
  Future<void> delete(String reviewId) async {
    final response = await _request(
      'DELETE',
      _uri([reviewId, 'delete']),
      authenticated: true,
    );
    if (response.statusCode != 204) throw StateError('Review not deleted');
  }

  @override
  Future<ReviewReportResult> create(ReviewReportDraft report) async {
    if (accessToken?.isNotEmpty != true) {
      return ReviewReportResult.unauthenticated;
    }
    try {
      final response = await _request(
        'POST',
        baseUrl.resolve('/api/v1/reviews/reports/'),
        authenticated: true,
        body: {
          'review': report.reviewId,
          'reason': report.reason.apiCode,
          'description': report.description ?? '',
        },
      );
      if (response.statusCode == 201) return ReviewReportResult.sent;
      if (response.statusCode == 400) return ReviewReportResult.validationError;
      if (response.statusCode == 401) return ReviewReportResult.unauthenticated;
      if (response.statusCode == 403) {
        final value = _json(response);
        return value is Map && value['code'] == 'ACCOUNT_BLOCKED'
            ? ReviewReportResult.accountBlocked
            : ReviewReportResult.forbidden;
      }
      if (response.statusCode == 409) {
        final value = _json(response);
        return value is Map && value['code'] == 'DUPLICATE_REPORT'
            ? ReviewReportResult.duplicate
            : ReviewReportResult.serverError;
      }
      return ReviewReportResult.serverError;
    } on AccountBlockedException {
      return ReviewReportResult.accountBlocked;
    } on SessionRejected {
      return ReviewReportResult.unauthenticated;
    } on TimeoutException {
      return ReviewReportResult.connectionError;
    } on http.ClientException {
      return ReviewReportResult.connectionError;
    } catch (_) {
      return ReviewReportResult.connectionError;
    }
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
  }
}
