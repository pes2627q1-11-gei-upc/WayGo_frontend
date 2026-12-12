import '../models/review_report.dart';

abstract interface class ReviewReporter {
  Future<ReviewReportResult> create(ReviewReportDraft report);
}
