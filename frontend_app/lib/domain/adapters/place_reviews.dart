import '../models/place_review.dart';
import 'review_publisher.dart';

abstract interface class PlaceReviews implements ReviewPublisher {
  Future<List<PlaceReview>> list(String pointId);
  void dispose();
}
