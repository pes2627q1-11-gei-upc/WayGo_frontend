enum ReviewReaction { like, dislike }

class ReviewReactionState {
  const ReviewReactionState({
    required this.likes,
    required this.dislikes,
    required this.reaction,
  });

  final int likes;
  final int dislikes;
  final ReviewReaction? reaction;
}
