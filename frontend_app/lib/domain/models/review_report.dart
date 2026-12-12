enum ReviewReportReason {
  offensiveLanguage('offensive_language'),
  harassment('harassment'),
  hateSpeech('hate_speech'),
  spam('spam'),
  misinformation('misinformation'),
  inappropriateContent('inappropriate_content'),
  other('other');

  const ReviewReportReason(this.internalKey);

  /// Client-side key only. Map to the backend enum after its contract is confirmed.
  final String internalKey;
}

class ReviewReportDraft {
  const ReviewReportDraft({
    required this.reviewId,
    required this.reason,
    this.description,
  });

  final String reviewId;
  final ReviewReportReason reason;
  final String? description;
}

enum ReviewReportResult {
  sent,
  duplicate,
  unauthenticated,
  forbidden,
  validationError,
  serverError,
  connectionError,
  unavailable,
}
