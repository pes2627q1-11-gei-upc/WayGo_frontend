import '../models/review_draft.dart';

abstract interface class ReviewEditor {
  bool get isDemo;

  Future<void> update(String reviewId, ReviewDraft draft);
}
