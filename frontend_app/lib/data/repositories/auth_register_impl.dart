import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/auth_register.dart';

class AuthRegisterImpl implements AuthRegister {
  const AuthRegisterImpl({required this.baseUrl});

  final Uri baseUrl;

  @override
  Future<void> registerUser({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      baseUrl.resolve('/api/auth/register/'),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'name': name,
        'username': username,
        'email': email,
        'password': password,
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
        'Error al registrar el usuario (HTTP ${response.statusCode}).',
      );
    }
  }

  @override
  Future<String> verifyCode({
    required String email,
    required String code,
  }) async {
    final response = await http.post(
      baseUrl.resolve('/api/auth/verify-code/'),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'code': code,
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
        'Código de verificación incorrecto o expirado.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic> && decoded.containsKey('access')) {
      final token = decoded['access'];
      if (token is String && token.isNotEmpty) {
        return token;
      }
    }

    return '';
  }
}
