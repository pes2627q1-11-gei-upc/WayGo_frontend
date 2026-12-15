import 'package:flutter/foundation.dart';

import '../../domain/models/review_report.dart';
import '../../domain/use_cases/submit_review_report.dart';

class ReviewReportBloc extends ChangeNotifier {
  ReviewReportBloc(this._submit);

  final SubmitReviewReport _submit;
  bool submitting = false;
  ReviewReportResult? result;

  Future<ReviewReportResult> send(ReviewReportDraft draft) async {
    if (submitting) return ReviewReportResult.connectionError;
    submitting = true;
    result = null;
    notifyListeners();
    try {
      result = await _submit(draft);
    } catch (_) {
      result = ReviewReportResult.connectionError;
    } finally {
      submitting = false;
      notifyListeners();
    }
    return result!;
  }
}
