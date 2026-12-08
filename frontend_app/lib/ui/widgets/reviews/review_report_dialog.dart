import 'package:flutter/material.dart';

import '../../../domain/adapters/review_reporter.dart';
import '../../../l10n/localizations.dart';

class ReviewReportDialog extends StatefulWidget {
  const ReviewReportDialog({super.key, required this.submit});

  final Future<ReviewReportResult> Function(String reason) submit;

  @override
  State<ReviewReportDialog> createState() => _ReviewReportDialogState();
}

class _ReviewReportDialogState extends State<ReviewReportDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  bool _submitting = false;
  ReviewReportResult? _result;

  bool get _canSubmit =>
      !_submitting &&
      (_result == null || _result == ReviewReportResult.retryableFailure);

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_canSubmit || !_form.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _result = null;
    });
    ReviewReportResult result;
    try {
      result = await widget.submit(_reason.text.trim());
    } catch (_) {
      result = ReviewReportResult.retryableFailure;
    }
    if (!mounted) return;
    if (result == ReviewReportResult.sent) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = switch (_result) {
      ReviewReportResult.duplicate => l10n.reviewReportDuplicate,
      ReviewReportResult.forbidden => l10n.reviewReportForbidden,
      ReviewReportResult.retryableFailure => l10n.reviewReportError,
      ReviewReportResult.unavailable => l10n.reviewReportUnavailable,
      ReviewReportResult.sent || null => null,
    };
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        scrollable: true,
        title: Text(l10n.reportReview),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _reason,
                readOnly: !_canSubmit,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(labelText: l10n.reviewReportReason),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? l10n.reviewReportReasonRequired
                    : null,
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _canSubmit ? _submit : null,
            child: Text(
              _submitting
                  ? l10n.reviewReportSubmitting
                  : l10n.reviewReportSubmit,
            ),
          ),
        ],
      ),
    );
  }
}
