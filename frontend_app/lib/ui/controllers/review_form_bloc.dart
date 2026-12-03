import 'package:flutter/foundation.dart';

import '../../domain/adapters/review_publisher.dart';
import '../../domain/adapters/review_editor.dart';
import '../../domain/models/map_place.dart';
import '../../domain/models/place_review.dart';
import '../../domain/models/review_draft.dart';

class ReviewFormBloc extends ChangeNotifier {
  ReviewFormBloc(this.publisher, this.place, {this.editingReview, this.editor})
    : rating = editingReview?.rating ?? 0;

  final ReviewPublisher publisher;
  final MapPlace place;
  final PlaceReview? editingReview;
  final ReviewEditor? editor;
  int rating;
  bool busy = false;
  String? ratingError;
  String? commentError;
  String? error;
  bool _disposed = false;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  void selectRating(int value) {
    if (busy || value < 1 || value > 5) return;
    rating = value;
    ratingError = null;
    _update();
  }

  void commentChanged(String value) {
    if (commentError != null && value.trim().isNotEmpty) {
      commentError = null;
      _update();
    }
  }

  Future<ReviewDraft?> submit(String comment) async {
    if (busy) return null;
    if (editingReview != null && (!editingReview!.isOwn || editor == null)) {
      error = 'Solo puedes modificar tus propias reseñas.';
      _update();
      return null;
    }
    final trimmed = comment.trim();
    ratingError = rating == 0 ? 'Selecciona una valoración.' : null;
    // El comentario es opcional según el contrato de la API.
    commentError = null;
    error = null;
    if (ratingError != null || commentError != null) {
      _update();
      return null;
    }
    final draft = ReviewDraft(
      placeId: place.id,
      placeKind: place.kind,
      rating: rating,
      comment: trimmed,
    );
    busy = true;
    _update();
    try {
      if (editingReview case final review?) {
        await editor!.update(review.id, draft);
      } else {
        await publisher.publish(draft);
      }
      return draft;
    } catch (_) {
      error = editingReview == null
          ? 'No se pudo publicar la reseña. Inténtalo de nuevo.'
          : 'No se pudo modificar la reseña. Inténtalo de nuevo.';
      return null;
    } finally {
      busy = false;
      _update();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
