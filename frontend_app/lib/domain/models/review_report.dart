enum ReviewReportReason {
  inappropriateContent('INAPPROPRIATE_CONTENT'),
  spam('SPAM'),
  harassment('HARASSMENT'),
  falseInformation('FALSE_INFORMATION'),
  other('OTHER');

  const ReviewReportReason(this.apiCode);

  final String apiCode;
}

class ReviewReportDraft {
  const ReviewReportDraft({
    required this.reviewId,
    required this.reason,
    this.description,
  });

  final int reviewId;
  final ReviewReportReason reason;
  final String? description;
}

enum ReviewReportResult {
  sent,
  duplicate,
  unauthenticated,
  accountBlocked,
  forbidden,
  validationError,
  serverError,
  connectionError,
}
