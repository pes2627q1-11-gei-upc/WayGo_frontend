import 'review_reaction.dart';

class PlaceReview {
  const PlaceReview({
    required this.id,
    required this.author,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.isOwn = false,
    this.reactions = const ReviewReactionState(
      likes: 0,
      dislikes: 0,
      reaction: null,
    ),
  }) : assert(rating >= 1 && rating <= 5);

  final String id;
  final String author;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final bool isOwn;
  final ReviewReactionState reactions;

  PlaceReview withReactions(ReviewReactionState state) => PlaceReview(
    id: id,
    author: author,
    rating: rating,
    comment: comment,
    createdAt: createdAt,
    isOwn: isOwn,
    reactions: state,
  );
}
