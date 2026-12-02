import 'map_place.dart';

class ReviewDraft {
  const ReviewDraft({
    required this.placeId,
    required this.placeKind,
    required this.rating,
    required this.comment,
  });

  final String placeId;
  final PlaceKind placeKind;
  final int rating;
  final String comment;
}
