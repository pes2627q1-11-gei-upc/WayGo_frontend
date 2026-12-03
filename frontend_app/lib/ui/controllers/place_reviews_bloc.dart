import 'package:flutter/foundation.dart';

import '../../domain/adapters/place_reviews.dart';
import '../../domain/models/place_review.dart';

class PlaceReviewsBloc extends ChangeNotifier {
  PlaceReviewsBloc(this.source);
  final PlaceReviews source;
  List<PlaceReview> reviews = const [];
  bool loading = false;
  bool failed = false;
  bool deleting = false;
  bool _disposed = false;
  int _request = 0;

  double? get average => reviews.isEmpty
      ? null
      : reviews.fold<int>(0, (total, review) => total + review.rating) /
            reviews.length;

  Future<void> load(String pointId) async {
    final request = ++_request;
    loading = true;
    failed = false;
    reviews = const [];
    if (!_disposed) notifyListeners();
    try {
      final result = await source.list(pointId);
      if (!_disposed && request == _request) reviews = result;
    } catch (_) {
      if (!_disposed && request == _request) failed = true;
    } finally {
      if (!_disposed && request == _request) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> delete(String pointId, PlaceReview review) async {
    if (_disposed ||
        deleting ||
        !review.isOwn ||
        !reviews.any((item) => item.id == review.id && item.isOwn)) {
      return false;
    }
    deleting = true;
    final request = _request;
    notifyListeners();
    try {
      await source.delete(review.id);
      if (!_disposed && request == _request) {
        await load(pointId);
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!_disposed) {
        deleting = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
