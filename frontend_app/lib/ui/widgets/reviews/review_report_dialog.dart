import 'package:flutter/material.dart';

import '../../../domain/models/review_report.dart';
import '../../../l10n/localizations.dart';

typedef ReviewReportSubmit = Future<ReviewReportResult> Function(
  ReviewReportDraft report,
);

class ReviewReportDialog extends StatefulWidget {
  const ReviewReportDialog({
    super.key,
    required this.reviewId,
    required this.submit,
  });

  final String reviewId;
  final ReviewReportSubmit submit;

  @override
  State<ReviewReportDialog> createState() => _ReviewReportDialogState();
}

class _ReviewReportDialogState extends State<ReviewReportDialog> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  ReviewReportReason? _reason;
  bool _submitting = false;
  ReviewReportResult? _result;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  String _reasonLabel(BuildContext context, ReviewReportReason reason) {
    final l10n = context.l10n;
    return switch (reason) {
      ReviewReportReason.offensiveLanguage => l10n.reportReasonOffensive,
      ReviewReportReason.harassment => l10n.reportReasonHarassment,
      ReviewReportReason.hateSpeech => l10n.reportReasonHate,
      ReviewReportReason.spam => l10n.reportReasonSpam,
      ReviewReportReason.misinformation => l10n.reportReasonMisinformation,
      ReviewReportReason.inappropriateContent => l10n.reportReasonInappropriate,
      ReviewReportReason.other => l10n.reportReasonOther,
    };
  }

  String? _errorText(BuildContext context) {
    final l10n = context.l10n;
    return switch (_result) {
      ReviewReportResult.duplicate => l10n.reviewReportDuplicate,
      ReviewReportResult.unauthenticated => l10n.reviewReportUnauthenticated,
      ReviewReportResult.forbidden => l10n.reviewReportForbidden,
      ReviewReportResult.validationError => l10n.reviewReportValidationError,
      ReviewReportResult.serverError => l10n.reviewReportServerError,
      ReviewReportResult.connectionError => l10n.reviewReportConnectionError,
      ReviewReportResult.unavailable => l10n.reviewReportUnavailable,
      ReviewReportResult.sent || null => null,
    };
  }

  Future<void> _submit() async {
    if (_submitting || !_form.currentState!.validate() || _reason == null) {
      return;
    }
    setState(() {
      _submitting = true;
      _result = null;
    });
    final draft = ReviewReportDraft(
      reviewId: widget.reviewId,
      reason: _reason!,
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
    );
    ReviewReportResult result;
    try {
      result = await widget.submit(draft);
    } catch (_) {
      result = ReviewReportResult.connectionError;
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
    final error = _errorText(context);
    final media = MediaQuery.of(context);
    const animationDuration = Duration(milliseconds: 240);
    const sheetHeightFactor = 0.72;
    final availableHeight =
        media.size.height -
        media.viewInsets.bottom -
        media.padding.top -
        media.padding.bottom;
    final heightFactor = media.viewInsets.bottom == 0
        ? sheetHeightFactor
        : (availableHeight / media.size.height).clamp(0.0, sheetHeightFactor);

    return PopScope(
      canPop: !_submitting,
      child: AnimatedPadding(
        duration: animationDuration,
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: AnimatedContainer(
          duration: animationDuration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          height: media.size.height * heightFactor,
          width: double.infinity,
          child: Material(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.flag_outlined,
                          color: Color(0xFF2B4E3E),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.reportReview,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 6),
                              Text(l10n.reviewReportIntro),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Form(
                      key: _form,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        children: [
                          DropdownButtonFormField<ReviewReportReason>(
                            initialValue: _reason,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: l10n.reviewReportReasonRequiredLabel,
                            ),
                            hint: Text(l10n.reviewReportReasonHint),
                            items: ReviewReportReason.values
                                .map(
                                  (reason) => DropdownMenuItem(
                                    value: reason,
                                    child: Text(_reasonLabel(context, reason)),
                                  ),
                                )
                                .toList(),
                            onChanged: _submitting
                                ? null
                                : (value) => setState(() {
                                    _reason = value;
                                    _result = null;
                                  }),
                            validator: (value) => value == null
                                ? l10n.reviewReportReasonRequired
                                : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _description,
                            readOnly: _submitting,
                            minLines: 3,
                            maxLines: 4,
                            maxLength: 500,
                            decoration: InputDecoration(
                              labelText: l10n.reviewReportDescription,
                              hintText: l10n.reviewReportDescriptionHint,
                              alignLabelWithHint: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              counterText: '${_description.text.length}/500',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 8),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                error,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _submitting
                                ? null
                                : () => Navigator.of(context).pop(),
                            child: Text(l10n.cancel),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _submitting || _reason == null
                                ? null
                                : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF6BA747),
                              foregroundColor: Colors.white,
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(l10n.reviewReportSubmit),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
