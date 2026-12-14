import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;

import '../../domain/models/map_place.dart';
import '../../domain/models/availability_alert.dart';
import '../../firebase_options.dart';
import 'session_store.dart';

class AvailabilityAlertException implements Exception {
  const AvailabilityAlertException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Obtiene un FID real, no el token FCM. La configuración del proyecto Firebase
/// debe estar instalada antes de poder usar esta operación.
Future<String> availabilityInstallationId() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    final permission = await FirebaseMessaging.instance.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied ||
        permission.authorizationStatus == AuthorizationStatus.notDetermined) {
      throw const AvailabilityAlertException(
        'Activa el permiso de notificaciones para recibir el aviso.',
      );
    }
    final registration = FirebaseMessaging.instance.onRegistered
        .where((fid) => fid.trim().isNotEmpty)
        .timeout(const Duration(seconds: 15))
        .first;
    final (fid, _) = await (
      registration,
      FirebaseMessaging.instance.register(),
    ).wait;
    return fid;
  } on AvailabilityAlertException {
    rethrow;
  } catch (_) {
    throw const AvailabilityAlertException(
      'No se pudo preparar Firebase para recibir avisos. Comprueba la configuración de la aplicación.',
    );
  }
}

class ApiAvailabilityAlerts {
  ApiAvailabilityAlerts({
    required this.baseUrl,
    required this.accessToken,
    this.isGuest = false,
    http.Client? client,
    SessionStore? sessions,
    Future<String> Function()? installationId,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _sessions = sessions ?? SessionStore.instance,
       _installationId = installationId ?? availabilityInstallationId;

  final Uri baseUrl;
  final String accessToken;
  final bool isGuest;
  final http.Client _client;
  final bool _ownsClient;
  final SessionStore _sessions;
  final Future<String> Function() _installationId;

  void dispose() {
    if (_ownsClient) _client.close();
  }

  Future<bool> isActiveFor(MapPlace place) async =>
      (await list()).any((alert) => alert.matchesPlace(place));

  Future<void> deleteForPlace(MapPlace place) async {
    for (final alert in await list()) {
      if (alert.matchesPlace(place)) {
        await delete(alert.id);
        return;
      }
    }
  }

  Future<http.Response> _post(String path, Map<String, String> body) =>
      _sessions.authorized(
        baseUrl,
        accessToken,
        (token) => _client
            .post(
              baseUrl.resolve(path),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 15)),
        write: true,
      );

  Future<void> delete(int alertId) async {
    if (isGuest || accessToken.isEmpty) {
      throw const AvailabilityAlertException(
        'Inicia sesión para eliminar tus avisos.',
      );
    }
    try {
      final response = await _sessions.authorized(
        baseUrl,
        accessToken,
        (token) => _client
            .delete(
              baseUrl.resolve('/api/v1/stations/availability-alerts/$alertId/'),
              headers: {
                'Authorization': 'Bearer $token',
                'Accept': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 15)),
        write: true,
      );
      // Un reintento o el envío automático pueden haber retirado ya este aviso.
      if (response.statusCode == 204 || response.statusCode == 404) return;
      throw const AvailabilityAlertException('No se pudo eliminar el aviso.');
    } on SessionRejected {
      throw const AvailabilityAlertException(
        'Tu sesión ha caducado. Vuelve a iniciar sesión.',
      );
    } on TimeoutException {
      throw const AvailabilityAlertException(
        'La solicitud ha tardado demasiado. Reintenta.',
      );
    } on http.ClientException {
      throw const AvailabilityAlertException(
        'No se pudo conectar. Comprueba tu conexión.',
      );
    }
  }

  Future<List<PendingAvailabilityAlert>> list() async {
    if (isGuest || accessToken.isEmpty) {
      throw const AvailabilityAlertException(
        'Inicia sesión para consultar tus avisos.',
      );
    }
    try {
      final response = await _sessions.authorized(
        baseUrl,
        accessToken,
        (token) => _client
            .get(
              baseUrl.resolve('/api/v1/stations/availability-alerts/'),
              headers: {
                'Authorization': 'Bearer $token',
                'Accept': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 15)),
      );
      if (response.statusCode != 200) {
        throw const AvailabilityAlertException(
          'No se pudieron consultar tus avisos.',
        );
      }
      final data = jsonDecode(response.body);
      if (data is! List) {
        throw const FormatException('Lista de avisos inválida');
      }
      final alerts = <PendingAvailabilityAlert>[];
      for (final row in data) {
        if (row is! Map<String, dynamic> ||
            row['id'] is! int ||
            row['point_id'] is! String ||
            (row['point_id'] as String).isEmpty ||
            row['point_name'] is! String ||
            !const ['bike', 'charging'].contains(row['kind']) ||
            row['active'] is! bool) {
          throw const FormatException('Aviso inválido');
        }
        final delivered = AvailabilityAlertEvents.instance.wasDelivered(
          row['id'] as int,
        );
        if (row['active'] == true || delivered) {
          alerts.add(
            PendingAvailabilityAlert(
              id: row['id'] as int,
              pointId: row['point_id'] as String,
              pointName: row['point_name'] as String,
              kind: row['kind'] as String,
              delivered: delivered,
            ),
          );
        }
      }
      return alerts;
    } on SessionRejected {
      throw const AvailabilityAlertException(
        'Tu sesión ha caducado. Vuelve a iniciar sesión.',
      );
    } on TimeoutException {
      throw const AvailabilityAlertException(
        'La consulta ha tardado demasiado. Reintenta.',
      );
    } on http.ClientException {
      throw const AvailabilityAlertException(
        'No se pudo conectar. Comprueba tu conexión.',
      );
    } on FormatException {
      throw const AvailabilityAlertException(
        'El servidor devolvió una lista de avisos inválida.',
      );
    }
  }

  /// True: aviso nuevo (201); false: aviso activo existente (200).
  Future<bool> create(MapPlace station) async {
    if (isGuest || accessToken.isEmpty) {
      throw const AvailabilityAlertException(
        'Inicia sesión con una cuenta para crear avisos.',
      );
    }
    if (!station.canRequestAvailability) {
      throw AvailabilityAlertException(
        station.kind == PlaceKind.bikeStation
            ? 'Solo puedes activar un aviso si la estación confirma que tiene 0 bicicletas.'
            : 'Este punto de carga no informa de su estado.',
      );
    }
    final kind = station.kind == PlaceKind.bikeStation ? 'bike' : 'charging';
    try {
      final fid = await _installationId().timeout(const Duration(seconds: 20));
      if (fid.trim().isEmpty) {
        throw const AvailabilityAlertException(
          'No se pudo identificar esta instalación.',
        );
      }
      // Se conserva antes del POST para poder limpiar también un registro
      // aceptado por el servidor cuya respuesta se haya perdido.
      await _sessions.rememberInstallation(fid);
      final registration = await _post('/api/auth/fcm-installation/', {
        'fid': fid,
      });
      if (registration.statusCode != 201) _fail(registration);
      final response = await _post('/api/v1/stations/availability-alerts/', {
        'kind': kind,
        'point_id': station.id,
      });
      if (response.statusCode != 200 && response.statusCode != 201) {
        _fail(response);
      }
      final result = jsonDecode(response.body);
      if (result is! Map<String, dynamic> ||
          result['id'] == null ||
          result['point_id'] != station.id ||
          result['kind'] != kind ||
          result['active'] is! bool) {
        throw const AvailabilityAlertException(
          'El servidor devolvió un aviso no válido.',
        );
      }
      return response.statusCode == 201;
    } on TimeoutException {
      throw const AvailabilityAlertException(
        'La solicitud ha tardado demasiado. Puedes reintentar; no se duplicará un aviso activo.',
      );
    } on SessionRejected {
      throw const AvailabilityAlertException(
        'Tu sesión ha caducado. Vuelve a iniciar sesión.',
      );
    } on http.ClientException {
      throw const AvailabilityAlertException(
        'No se pudo conectar. Comprueba tu conexión y reintenta.',
      );
    } on FormatException {
      throw const AvailabilityAlertException(
        'No se pudo interpretar la respuesta del servidor.',
      );
    }
  }

  Never _fail(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const AvailabilityAlertException(
        'Inicia sesión con una cuenta para crear avisos.',
      );
    }
    if (response.statusCode == 400) {
      throw const AvailabilityAlertException(
        'No se pudo crear el aviso. Comprueba que la estación existe y que el dispositivo está registrado.',
      );
    }
    throw const AvailabilityAlertException(
      'No se pudo crear el aviso. Inténtalo de nuevo.',
    );
  }
}
