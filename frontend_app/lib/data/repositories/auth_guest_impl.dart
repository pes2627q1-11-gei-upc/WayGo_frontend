import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/auth_guest.dart';

class AuthGuestImpl implements AuthGuest {
  const AuthGuestImpl({required this.baseUrl});

  final Uri baseUrl;

  @override
  Future<String> createGuestSession() async {
    final response = await http.post(
      baseUrl.resolve('/api/auth/guest-session/'),
      headers: const {'Accept': 'application/json'},
    );

    if (response.statusCode != 201) {
      throw Exception(
        'No se pudo crear la sesión invitada (HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('La respuesta del servidor no es válida.');
    }

    final accessToken = decoded['access'];
    if (accessToken is! String || accessToken.trim().isEmpty) {
      throw const FormatException(
        'La respuesta del servidor no incluye un token válido.',
      );
    }

    return accessToken;
  }
}
