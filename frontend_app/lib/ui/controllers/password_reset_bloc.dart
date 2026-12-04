import 'package:flutter/foundation.dart';

import '../../domain/adapters/password_reset.dart';
import '../../domain/models/auth_session.dart';

class PasswordResetBloc extends ChangeNotifier {
  PasswordResetBloc(this.source, {required this.restoreSession});
  final PasswordReset source;
  final Future<AuthSession?> Function() restoreSession;
  AuthSession? retainedSession;
  bool sessionCheckFailed = false;
  bool busy = false;
  bool linkSent = false;
  bool completed = false;
  bool invalidLink = false;
  String? error;
  Map<String, String> fieldErrors = {};
  bool _disposed = false;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _start() {
    busy = true;
    error = null;
    fieldErrors = {};
    _update();
  }

  void _failed(Object failure) {
    if (failure is PasswordResetException) {
      error = failure.message;
      fieldErrors = failure.fieldErrors;
      invalidLink = failure.invalidLink;
    } else {
      error = 'No se pudo completar la solicitud. Inténtalo de nuevo.';
    }
  }

  Future<bool> request(String email) async {
    if (busy || completed) return false;
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalized)) {
      fieldErrors = {'email': 'Introduce un correo electrónico válido.'};
      error = null;
      _update();
      return false;
    }
    _start();
    try {
      await source.requestLink(normalized);
      linkSent = true;
      return true;
    } catch (failure) {
      _failed(failure);
      return false;
    } finally {
      busy = false;
      _update();
    }
  }

  Future<void> confirm(
    PasswordResetLink? link,
    String password,
    String confirmation,
  ) async {
    if (busy || completed || invalidLink) return;
    fieldErrors = {};
    error = null;
    if (link == null || link.uid.isEmpty || link.token.isEmpty) {
      invalidLink = true;
      error = 'El enlace no es válido o está incompleto. Solicita uno nuevo.';
    }
    if (password.length < 8) {
      fieldErrors['new_password'] = 'Utiliza al menos 8 caracteres.';
    } else if (RegExp(r'^\d+$').hasMatch(password)) {
      fieldErrors['new_password'] =
          'La contraseña no puede contener solo números.';
    }
    if (confirmation.isEmpty || confirmation != password) {
      fieldErrors['confirmation'] = 'Las contraseñas deben coincidir.';
    }
    if (invalidLink || fieldErrors.isNotEmpty) {
      _update();
      return;
    }
    _start();
    try {
      await source.confirm(
        uid: link!.uid,
        token: link.token,
        newPassword: password,
      );
      // El cambio ya se completó; la sesión se comprueba por separado.
      completed = true;
      await _checkSession();
    } catch (failure) {
      _failed(failure);
    } finally {
      busy = false;
      _update();
    }
  }

  Future<void> _checkSession() async {
    sessionCheckFailed = false;
    try {
      retainedSession = await restoreSession();
    } catch (_) {
      // Un fallo de red no debe cerrar ni borrar la sesión guardada.
      sessionCheckFailed = true;
    }
  }

  Future<void> retrySession() async {
    if (busy || !completed || !sessionCheckFailed) return;
    _start();
    await _checkSession();
    busy = false;
    _update();
  }
}
