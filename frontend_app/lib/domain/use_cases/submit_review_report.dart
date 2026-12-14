import '../adapters/review_reporter.dart';
import '../models/review_report.dart';

class SubmitReviewReport {
  const SubmitReviewReport(this.repository);

  final ReviewReporter repository;

  Future<ReviewReportResult> call(ReviewReportDraft report) =>
      repository.create(report);
}
