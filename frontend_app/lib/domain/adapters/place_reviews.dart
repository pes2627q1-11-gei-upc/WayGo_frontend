import '../models/place_review.dart';

abstract interface class PlaceReviews {
  Future<List<PlaceReview>> list(String pointId);
  void dispose();
}
