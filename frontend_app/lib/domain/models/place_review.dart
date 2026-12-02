class PlaceReview {
  const PlaceReview({
    required this.id,
    required this.author,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.isOwn = false,
  }) : assert(rating >= 1 && rating <= 5);

  final String id;
  final String author;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final bool isOwn;
}
