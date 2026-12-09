import '../models/place_review.dart';
import 'review_deleter.dart';
import 'review_editor.dart';
import 'review_publisher.dart';
import 'review_reactor.dart';

abstract interface class PlaceReviews
    implements ReviewPublisher, ReviewEditor, ReviewDeleter, ReviewReactor {
  Future<List<PlaceReview>> list(String pointId);
  void dispose();
}
