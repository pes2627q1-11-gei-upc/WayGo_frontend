import 'dart:convert';

import 'package:flutter/foundation.dart';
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
    final targetUrl = baseUrl.resolve('/api/auth/register/');
    debugPrint('[AuthRegister] Intentando registrar usuario en: $targetUrl');

    final http.Response response;
    try {
      response = await http.post(
        targetUrl,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Host': 'localhost:8080',
        },
        body: jsonEncode({
          'name': name,
          'username': username,
          'email': email,
          'password': password,
        }),
      );
    } catch (e) {
      debugPrint('[AuthRegister] Error de conexión: $e');
      throw const AuthApiException(
        'No se pudo conectar con el servidor. Verifica tu conexión a internet o la dirección del backend.',
      );
    }

    debugPrint(
      '[AuthRegister] Respuesta backend (HTTP ${response.statusCode}): ${response.body}',
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return;
    }

    _handleHttpError(
      response,
      defaultMessage:
          'No se pudo realizar el registro (HTTP ${response.statusCode}).',
    );
  }

  @override
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    final targetUrl = baseUrl.resolve('/api/auth/verify-email/');
    debugPrint('[AuthRegister] Intentando verificar email en: $targetUrl');

    final http.Response response;
    try {
      response = await http.post(
        targetUrl,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'code': code,
        }),
      );
    } catch (e) {
      debugPrint('[AuthRegister] Error de conexión al verificar email: $e');
      throw const AuthApiException(
        'No se pudo conectar con el servidor. Verifica tu conexión a internet o la dirección del backend.',
      );
    }

    debugPrint(
      '[AuthRegister] Respuesta verificar email (HTTP ${response.statusCode}): ${response.body}',
    );

    if (response.statusCode == 200) {
      return;
    }

    _handleHttpError(
      response,
      defaultMessage:
          'Código de verificación incorrecto o caducado.',
    );
  }

  @override
  Future<void> resendCode({
    required String email,
  }) async {
    final targetUrl = baseUrl.resolve('/api/auth/resend-code/');
    debugPrint('[AuthRegister] Intentando reenviar código en: $targetUrl');

    final http.Response response;
    try {
      response = await http.post(
        targetUrl,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'email': email,
        }),
      );
    } catch (e) {
      debugPrint('[AuthRegister] Error de conexión al reenviar código: $e');
      throw const AuthApiException(
        'No se pudo conectar con el servidor. Verifica tu conexión a internet o la dirección del backend.',
      );
    }

    debugPrint(
      '[AuthRegister] Respuesta reenviar código (HTTP ${response.statusCode}): ${response.body}',
    );

    if (response.statusCode == 200) {
      return;
    }

    _handleHttpError(
      response,
      defaultMessage:
          'No se pudo reenviar el código de verificación.',
    );
  }

  Never _handleHttpError(
    http.Response response, {
    required String defaultMessage,
  }) {
    String generalMessage = defaultMessage;
    final Map<String, String> fieldErrors = {};

    if (response.statusCode == 500) {
      generalMessage = 'Error interno del servidor (HTTP 500). Por favor, inténtalo más tarde.';
    } else if (response.statusCode == 404) {
      generalMessage = 'Ruta de la API no encontrada (HTTP 404). Verifica la configuración del backend.';
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('detail') && decoded['detail'] is String) {
          generalMessage = decoded['detail'] as String;
        }

        if (decoded.containsKey('non_field_errors')) {
          final nonField = decoded['non_field_errors'];
          if (nonField is List && nonField.isNotEmpty) {
            generalMessage = nonField.first.toString();
          }
        }

        decoded.forEach((key, value) {
          if (key != 'detail' && key != 'non_field_errors') {
            final errorStr = _extractErrorString(value);
            if (errorStr != null && errorStr.isNotEmpty) {
              fieldErrors[key] = _translateErrorMessage(key, errorStr);
            }
          }
        });

        if (fieldErrors.isNotEmpty) {
          final summaryList = fieldErrors.entries
              .map((e) => '${_fieldDisplayName(e.key)}: ${e.value}')
              .join('\n');
          generalMessage = summaryList;
        } else if (generalMessage == defaultMessage && decoded.isNotEmpty) {
          generalMessage = 'Error en el registro: ${response.body}';
        }
      } else if (decoded is List && decoded.isNotEmpty) {
        generalMessage = decoded.join('\n');
      } else {
        generalMessage = 'Error (${response.statusCode}): ${response.body}';
      }
    } catch (_) {
      generalMessage = 'Error (${response.statusCode}): ${response.body}';
    }

    throw AuthApiException(
      generalMessage,
      fieldErrors: fieldErrors.isNotEmpty ? fieldErrors : null,
      statusCode: response.statusCode,
    );
  }

  String _fieldDisplayName(String key) {
    switch (key) {
      case 'email':
        return 'Correo electrónico';
      case 'username':
        return 'Nombre de usuario';
      case 'name':
      case 'first_name':
      case 'last_name':
        return 'Nombre';
      case 'password':
        return 'Contraseña';
      default:
        return key;
    }
  }

  String? _extractErrorString(dynamic value) {
    if (value is String) return value;
    if (value is List && value.isNotEmpty) {
      return value.map((e) => e.toString()).join('\n');
    }
    return null;
  }

  String _translateErrorMessage(String field, String original) {
    final lower = original.toLowerCase();

    if (lower.contains('user with this email address already exists') ||
        (lower.contains('already exists') && field == 'email')) {
      return 'Este correo electrónico ya está registrado.';
    }
    if (lower.contains('user with that username already exists') ||
        (lower.contains('already exists') && field == 'username')) {
      return 'Este nombre de usuario ya está en uso.';
    }
    if (lower.contains('enter a valid email address')) {
      return 'Introduce un correo electrónico válido.';
    }
    if (lower.contains('this field may not be blank') ||
        lower.contains('this field is required')) {
      return 'Este campo es obligatorio.';
    }
    if (lower.contains('ensure this field has no more than')) {
      return 'El campo excede el límite de caracteres permitido.';
    }
    if (lower.contains('password is too short')) {
      return 'La contraseña es demasiado corta.';
    }

    return original;
  }
}
