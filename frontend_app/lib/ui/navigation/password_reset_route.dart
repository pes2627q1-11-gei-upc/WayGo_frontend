import 'package:flutter/material.dart';

import '../../domain/adapters/password_reset.dart';
import '../screens/password_reset_screen.dart';

Route<void>? passwordResetRoute(String? name, Uri baseUrl) {
  final uri = Uri.tryParse(name ?? '');
  if (uri == null ||
      (uri.path != '/reset-password' && uri.path != '/reset-password/')) {
    return null;
  }
  return MaterialPageRoute<void>(
    // No incluimos uid ni token en el nombre de ruta ni en la navegación al login.
    settings: const RouteSettings(name: '/reset-password'),
    builder: (_) => PasswordResetScreen(
      baseUrl: baseUrl,
      confirmMode: true,
      link: PasswordResetLink.fromRoute(name),
    ),
  );
}
