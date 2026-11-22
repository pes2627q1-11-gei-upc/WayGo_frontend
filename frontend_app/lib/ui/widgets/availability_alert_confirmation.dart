import 'package:flutter/material.dart';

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
              title: const Text('Desactivar aviso'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('¿Estás seguro de que quieres desactivar el aviso de disponibilidad?'),
                  const SizedBox(height: 8),
                  Text(stationName),
                  if (submitting) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 16),
                    Text(error!),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: submitting ? null : () async {
                    final deactivate = deactivateAlert;
                    if (deactivate == null) {
                      updateDialog(() {
                        error = 'La desactivación estará disponible próximamente. Tu aviso sigue activo.';
                      });
                      return;
                    }
                    updateDialog(() { submitting = true; error = null; });
                    try {
                      await deactivate();
                      if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    } catch (_) {
                      if (dialogContext.mounted) {
                        updateDialog(() {
                          submitting = false;
                          error = 'No se pudo desactivar el aviso. Inténtalo de nuevo.';
                        });
                      }
                    }
                  },
                  child: const Text('Aceptar'),
                ),
              ],
            ),
          ),
        ),
      );

}
