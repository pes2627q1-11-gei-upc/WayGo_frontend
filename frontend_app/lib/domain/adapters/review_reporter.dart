enum ReviewReportResult {
  sent,
  duplicate,
  forbidden,
  retryableFailure,
  unavailable,
}

/// [ReviewReportResult.sent] requires confirmation from the reporting service.
typedef ReviewReporter =
    Future<ReviewReportResult> Function(String reviewId, String reason);
