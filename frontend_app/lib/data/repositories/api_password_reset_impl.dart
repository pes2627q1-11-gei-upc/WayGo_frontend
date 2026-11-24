import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/password_reset.dart';

class ApiPasswordResetImpl implements PasswordReset {
  ApiPasswordResetImpl({required this.baseUrl, http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;
  final Uri baseUrl;
  final http.Client _client;
  final bool _ownsClient;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  @override
  Future<void> requestLink(String email) => _post('request', {'email': email});

  @override
  Future<void> confirm({
    required String uid,
    required String token,
    required String newPassword,
  }) => _post('confirm', {
    'uid': uid,
    'token': token,
    'new_password': newPassword,
  });

  Future<void> _post(String action, Map<String, String> body) async {
    final http.Response response;
    try {
      // Estos endpoints son públicos: no necesitan los JWT de la sesión.
      response = await _client
          .post(
            baseUrl.resolve('/api/auth/password-reset/$action/'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const PasswordResetException(
        'El servidor tarda en responder. Inténtalo de nuevo.',
      );
    } catch (_) {
      throw const PasswordResetException(
        'No se pudo conectar con el servidor. Comprueba la conexión e inténtalo de nuevo.',
      );
    }
    if (response.statusCode == 200) return;
    if (response.statusCode == 429) {
      throw const PasswordResetException(
        'Has realizado demasiados intentos. Espera unos minutos antes de volver a intentarlo.',
      );
    }
    if (response.statusCode == 400) {
      try {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map) {
          if (data.containsKey('token') || data.containsKey('uid')) {
            throw const PasswordResetException(
              'El enlace no es válido o ha caducado. Solicita uno nuevo.',
              invalidLink: true,
            );
          }
          final fields = <String, String>{};
          for (final key in ['email', 'new_password']) {
            final value = data[key];
            final text = value is List
                ? value.whereType<String>().join('\n')
                : value is String
                ? value
                : '';
            if (text.isNotEmpty) fields[key] = text;
          }
          if (fields.isNotEmpty) {
            throw PasswordResetException(
              'Revisa los campos indicados.',
              fieldErrors: fields,
            );
          }
        }
      } on PasswordResetException {
        rethrow;
      } catch (_) {
        /* Nunca mostramos una respuesta HTML o datos internos. */
      }
    }
    throw const PasswordResetException(
      'No se pudo completar la solicitud. Inténtalo de nuevo.',
    );
  }
}
