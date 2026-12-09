import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

Future<bool?> confirmAvailabilityAlertRemoval(
  BuildContext context, {
  required String stationName,
  required Future<void> Function()? deactivateAlert,
}) async {
  bool submitting = false;
  String? error;
  return await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, updateDialog) => PopScope(
        canPop: !submitting,
        child: AlertDialog(
          title: Text(dialogContext.l10n.disableAlert),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dialogContext.l10n.disableAlertConfirmation),
              const SizedBox(height: 8),
              Text(stationName),
              if (submitting) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],
              if (error != null) ...[const SizedBox(height: 16), Text(error!)],
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.l10n.cancel),
            ),
            TextButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final deactivate = deactivateAlert;
                      if (deactivate == null) {
                        updateDialog(() {
                          error = dialogContext.l10n.disableAlertComingSoon;
                        });
                        return;
                      }
                      updateDialog(() {
                        submitting = true;
                        error = null;
                      });
                      try {
                        await deactivate();
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (_) {
                        if (dialogContext.mounted) {
                          updateDialog(() {
                            submitting = false;
                            error = dialogContext.l10n.disableAlertError;
                          });
                        }
                      }
                    },
              child: Text(dialogContext.l10n.accept),
            ),
          ],
        ),
      ),
    ),
  );
}
