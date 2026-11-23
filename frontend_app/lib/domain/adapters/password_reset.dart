abstract interface class PasswordReset {
  Future<void> requestLink(String email);
  Future<void> confirm({
    required String uid,
    required String token,
    required String newPassword,
  });
}

class PasswordResetException implements Exception {
  const PasswordResetException(
    this.message, {
    this.fieldErrors = const {},
    this.invalidLink = false,
  });
  final String message;
  final Map<String, String> fieldErrors;
  final bool invalidLink;
}

/// El token solo se conserva en memoria mientras está abierta la pantalla.
class PasswordResetLink {
  const PasswordResetLink({required this.uid, required this.token});
  final String uid;
  final String token;

  static PasswordResetLink? fromRoute(String? route) {
    final uri = Uri.tryParse(route ?? '');
    if (uri == null ||
        (uri.path != '/reset-password' && uri.path != '/reset-password/') ||
        uri.fragment.isNotEmpty) {
      return null;
    }
    final Map<String, List<String>> parameters;
    try {
      parameters = uri.queryParametersAll;
    } on FormatException {
      return null;
    }
    final uids = parameters['uid'];
    final tokens = parameters['token'];
    if (uids?.length != 1 || tokens?.length != 1) return null;
    final uid = uids!.single;
    final token = tokens!.single;
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(uid) ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(token) ||
        uid.length > 256 ||
        token.length > 512) {
      return null;
    }
    return PasswordResetLink(uid: uid, token: token);
  }
}
