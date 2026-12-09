import '../models/review_draft.dart';

abstract interface class ReviewPublisher {
  bool get isDemo;

  Future<void> publish(ReviewDraft draft);
}
