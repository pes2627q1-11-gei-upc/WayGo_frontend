import '../models/review_reaction.dart';

abstract interface class ReviewReactor {
  Future<ReviewReactionState> react(String reviewId, ReviewReaction? reaction);
}
