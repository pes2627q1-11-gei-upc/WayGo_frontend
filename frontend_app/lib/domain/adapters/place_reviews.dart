import '../models/place_review.dart';
import 'review_editor.dart';
import 'review_publisher.dart';

abstract interface class PlaceReviews implements ReviewPublisher, ReviewEditor {
  Future<List<PlaceReview>> list(String pointId);
  void dispose();
}
