import 'dart:convert';
import 'session_store.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/adapters/auth_login.dart';
import '../../domain/models/auth_session.dart';

class AuthLoginImpl implements AuthLogin {
  const AuthLoginImpl({required this.baseUrl, this.client});

  final Uri baseUrl;
  final http.Client? client;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    final targetUrl = baseUrl.resolve('/api/auth/login/');
    debugPrint('[AuthLogin] Intentando iniciar sesión en: $targetUrl');

    final http.Response response;
    try {
      response = await (client?.post ?? http.post)(
        targetUrl,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Host': 'localhost:8080',
        },
        body: jsonEncode({
          'identifier': identifier,
          'password': password,
        }),
      );
    } catch (e) {
      debugPrint('[AuthLogin] Error de conexión: $e');
      throw const AuthApiException(
        'No se pudo conectar con el servidor. Verifica tu conexión a internet o la dirección del backend.',
      );
    }

    debugPrint('[AuthLogin] Respuesta backend (HTTP ${response.statusCode})');

    if (response.statusCode == 200) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final session = AuthSession.fromJson(decoded);
          await SessionStore.instance.save(session);
          return session;
        }
      } catch (e) {
        throw const AuthApiException('No se pudo recuperar o guardar la sesión. Inténtalo de nuevo.');
      }
    }

    if (response.statusCode == 401) {
      throw const AuthApiException(
        'El correo electrónico/usuario o la contraseña son incorrectos.',
        statusCode: 401,
      );
    }

    _handleHttpError(
      response,
      defaultMessage: 'No se pudo iniciar sesión (HTTP ${response.statusCode}).',
    );
  }

  @override
  Future<AuthSession> loginWithGoogle({
    required String idToken,
  }) async {
    final targetUrl = baseUrl.resolve('/api/auth/google/');
    debugPrint('[AuthLogin] Intentando iniciar sesión con Google en: $targetUrl');

    final http.Response response;
    try {
      response = await (client?.post ?? http.post)(
        targetUrl,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Host': 'localhost:8080',
        },
        body: jsonEncode({
          'id_token': idToken,
        }),
      ).timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('[AuthLogin] Error de conexión con Google Auth: $e');
      throw const AuthApiException(
        'No se pudo conectar con el servidor. Verifica tu conexión a internet o la dirección del backend.',
      );
    }

    debugPrint('[AuthLogin] Respuesta backend Google Auth (HTTP ${response.statusCode})');

    if (response.statusCode == 200 || response.statusCode == 201) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final session = AuthSession.fromJson(decoded);
          await SessionStore.instance.save(session);
          return session;
        }
      } catch (e) {
        throw const AuthApiException('No se pudo recuperar o guardar la sesión de Google. Inténtalo de nuevo.');
      }
    }

    _handleHttpError(
      response,
      defaultMessage: 'No se pudo iniciar sesión con Google (HTTP ${response.statusCode}).',
    );
  }

  @override
  Future<void> logout({
    required String refreshToken,
    String? accessToken,
  }) async {
    try {
      await SessionStore.instance.logout(baseUrl, refreshToken, accessToken);
    } catch (_) {
      // Local credentials have already been removed, even while offline.
    }
  }

  Never _handleHttpError(http.Response response, {required String defaultMessage}) {
    String generalMessage = defaultMessage;
    final Map<String, String> fieldErrors = {};

    if (response.statusCode == 500) {
      generalMessage = 'Error interno del servidor (HTTP 500). Por favor, inténtalo más tarde.';
    } else if (response.statusCode == 404) {
      generalMessage = 'Ruta de inicio de sesión no encontrada (HTTP 404).';
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('detail') && decoded['detail'] is String) {
          generalMessage = _translateGeneralDetail(decoded['detail'] as String);
        }

        if (decoded.containsKey('non_field_errors')) {
          final nonField = decoded['non_field_errors'];
          if (nonField is List && nonField.isNotEmpty) {
            generalMessage = _translateGeneralDetail(nonField.first.toString());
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
          generalMessage = 'Datos de acceso incorrectos (HTTP ${response.statusCode}).';
        }
      } else if (decoded is List && decoded.isNotEmpty) {
        generalMessage = decoded.join('\n');
      }
    } catch (_) {
      generalMessage = 'Error (${response.statusCode})';
    }

    throw AuthApiException(
      generalMessage,
      fieldErrors: fieldErrors.isNotEmpty ? fieldErrors : null,
      statusCode: response.statusCode,
    );
  }

  String _fieldDisplayName(String key) {
    switch (key) {
      case 'identifier':
      case 'email':
      case 'username':
        return 'Correo o usuario';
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

  String _translateGeneralDetail(String detail) {
    final lower = detail.toLowerCase();
    if (lower.contains('email or password is incorrect') ||
        lower.contains('invalid credentials') ||
        lower.contains('unable to log in')) {
      return 'El correo electrónico/usuario o la contraseña son incorrectos.';
    }
    return detail;
  }

  String _translateErrorMessage(String field, String original) {
    final lower = original.toLowerCase();

    if (lower.contains('this field may not be blank') ||
        lower.contains('this field is required')) {
      return 'Este campo es obligatorio.';
    }

    return original;
  }
}
