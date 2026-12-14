import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../domain/models/availability_alert.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../domain/models/auth_session.dart';
import 'account_blocked_response.dart';

class SessionRejected implements Exception {}

class SessionStore extends ChangeNotifier {
  SessionStore({
    FlutterSecureStorage? storage,
    http.Client? client,
    Future<void> Function()? unregisterNotifications,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _client = client ?? http.Client(),
       _unregisterNotifications =
           unregisterNotifications ?? _unregisterFirebase;
  static final instance = SessionStore();
  final FlutterSecureStorage _storage;
  final http.Client _client;
  static const _key = 'waygo.auth.session';
  static const _fidKey = 'waygo.notifications.fid';
  final Future<void> Function() _unregisterNotifications;

  static Future<void> _unregisterFirebase() async {
    if (Firebase.apps.isNotEmpty) {
      await FirebaseMessaging.instance.unregister().timeout(
        const Duration(seconds: 15),
      );
    }
  }

  Future<void> rememberInstallation(String fid) =>
      _storage.write(key: _fidKey, value: fid);

  Future<void> _removeInstallation(Uri baseUrl, String? token) async {
    try {
      final fid = await _storage.read(key: _fidKey);
      if (fid != null && token?.isNotEmpty == true) {
        final response = await _client
            .delete(
              baseUrl.resolve('/api/auth/fcm-installation/'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({'fid': fid}),
            )
            .timeout(const Duration(seconds: 15));
        if (response.statusCode == 204) await _storage.delete(key: _fidKey);
      }
    } catch (error) {
      debugPrint('No se pudo desvincular la instalación del servidor: $error');
    } finally {
      // También corta la recepción si no hay red o la instalación es anterior
      // a la persistencia del FID. No impide cerrar la sesión local.
      try {
        await _unregisterNotifications();
      } catch (error) {
        debugPrint('No se pudo desregistrar Firebase: $error');
      }
    }
  }

  AuthSession? session;
  String? accountBlockedMessage;
  bool get isBlocked => session?.isBlocked ?? false;
  int _generation = 0;
  Future<void> _writes = Future.value();
  Future<String>? _refreshing;
  bool _ended = false;
  bool get acceptsNotificationOpen => !_ended;
  bool _loggingOut = false;
  Map<String, dynamic>? _rotatedDuringLogout;

  Future<void> _write(String? value) {
    final next = _writes.then(
      (_) => value == null
          ? _storage.delete(key: _key)
          : _storage.write(key: _key, value: value),
    );
    _writes = next.catchError((Object _) {});
    return next;
  }

  void beginGuestSession() {
    if (session != null) return;
    _ended = false;
  }

  Future<void> save(AuthSession value) async {
    if (value.isGuest || value.access.isEmpty || value.refresh.isEmpty) {
      throw const FormatException('Sesión incompleta');
    }
    _generation++;
    AvailabilityAlertEvents.instance.clear();
    _ended = false;
    session = value;
    accountBlockedMessage = null;
    await _write(jsonEncode(value.toJson()));
    notifyListeners();
  }

  Future<void> updateBlocked(bool value, {String? message}) async {
    final current = session;
    if (current == null || current.isBlocked == value) {
      if (value && message?.trim().isNotEmpty == true) {
        accountBlockedMessage = message!.trim();
      }
      return;
    }
    session = current.copyWith(isBlocked: value);
    accountBlockedMessage = value && message?.trim().isNotEmpty == true
        ? message!.trim()
        : null;
    await _write(jsonEncode(session!.toJson()));
    notifyListeners();
  }

  Future<void> clear({bool rejected = false}) async {
    _generation++;
    _ended = true;
    AvailabilityAlertEvents.instance.clear();
    session = null;
    accountBlockedMessage = null;
    _refreshing = null;
    await _write(null);
    if (rejected) notifyListeners();
  }

  static bool expired(String token) {
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      ) as Map<String, dynamic>;
      return (payload['exp'] as num) * 1000 <=
          DateTime.now().millisecondsSinceEpoch + 10000;
    } catch (_) {
      return true;
    }
  }

  Future<AuthSession?> restore(Uri baseUrl) async {
    final generation = _generation;
    final saved = await _storage.read(key: _key);
    if (generation != _generation || saved == null) return null;
    try {
      session = AuthSession.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      if (session!.isGuest || session!.refresh.isEmpty) {
        await clear();
        return null;
      }
    } catch (_) {
      await clear();
      return null;
    }
    try {
      final token = await access(baseUrl);
      if (session!.isBlocked) {
        await _syncBlockedStatus(baseUrl, token, generation, notify: false);
        if (generation != _generation || session == null) return null;
      }
      notifyListeners();
      return session;
    } on SessionRejected {
      return null;
    } catch (_) {
      // A pending session must not authenticate requests until restoration succeeds.
      session = null;
      rethrow;
    }
  }

  /// Refreshes a cached blocked flag against the server when unblocked remotely.
  Future<void> refreshBlockedStatus(Uri baseUrl) async {
    final current = session;
    if (current == null || current.isGuest || !current.isBlocked) return;
    final generation = _generation;
    try {
      final token = await access(baseUrl);
      if (generation != _generation || session == null) return;
      await _syncBlockedStatus(baseUrl, token, generation, notify: true);
    } catch (_) {
      // Keep the cached flag if the server is temporarily unreachable.
    }
  }

  Future<void> _syncBlockedStatus(
    Uri baseUrl,
    String token,
    int generation, {
    required bool notify,
  }) async {
    try {
      final response = await _client
          .get(
            baseUrl.resolve('/api/auth/me/'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (generation != _generation || session == null) return;
      if (response.statusCode != 200) return;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map || data['is_blocked'] is! bool) return;
      final blocked = data['is_blocked'] as bool;
      if (session!.isBlocked == blocked) return;
      session = session!.copyWith(isBlocked: blocked);
      if (!blocked) accountBlockedMessage = null;
      await _write(jsonEncode(session!.toJson()));
      if (notify) notifyListeners();
    } catch (_) {
      // Keep the cached flag if the server is temporarily unreachable.
    }
  }

  Future<String> access(Uri baseUrl, {bool force = false}) async {
    final current = session;
    if (current == null) throw SessionRejected();
    if (!force && !expired(current.access)) return current.access;
    final pending = _refreshing;
    if (pending != null) return pending;
    final future = _refresh(baseUrl, current, _generation);
    _refreshing = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshing, future)) _refreshing = null;
    }
  }

  Future<String> _refresh(Uri baseUrl, AuthSession old, int generation) async {
    final response = await _client
        .post(
          baseUrl.resolve('/api/auth/token/refresh/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh': old.refresh}),
        )
        .timeout(const Duration(seconds: 15));
    if (generation != _generation) {
      if (_loggingOut && response.statusCode == 200) {
        _rotatedDuringLogout =
            jsonDecode(response.body) as Map<String, dynamic>;
      }
      throw SessionRejected();
    }
    if (response.statusCode == 401) {
      await clear(rejected: true);
      throw SessionRejected();
    }
    if (response.statusCode != 200) {
      throw Exception('No se pudo renovar la sesión. Inténtalo de nuevo.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['access'] as String;
    if (token.isEmpty) throw const FormatException('Token vacío');
    session = old.copyWith(
      access: token,
      refresh: data['refresh'] as String? ?? old.refresh,
    );
    await _write(jsonEncode(session!.toJson()));
    if (generation != _generation) throw SessionRejected();
    return token;
  }

  /// Uses the latest pair even when a screen still holds an older token.
  Future<http.Response> authorized(
    Uri baseUrl,
    String fallback,
    Future<http.Response> Function(String) send, {
    bool write = false,
  }) async {
    final current = session;
    if (write && current?.isBlocked == true) {
      return http.Response(
        jsonEncode({
          'code': 'ACCOUNT_BLOCKED',
          'detail': accountBlockedMessage ?? 'Your account has been blocked.',
        }),
        403,
        headers: const {'content-type': 'application/json'},
      );
    }
    if (current == null) {
      if (_ended) throw SessionRejected();
      final response = await send(fallback);
      await _observeBlockedResponse(response);
      return response;
    }
    final generation = _generation;
    final token = await access(baseUrl);
    var response = await send(token).timeout(const Duration(seconds: 15));
    await _observeBlockedResponse(response);
    if (response.statusCode != 401 || generation != _generation) {
      return response;
    }
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['code'] != 'token_not_valid') return response;
    } catch (_) {
      return response;
    }
    final latest = session;
    if (latest == null) throw SessionRejected();
    final renewed = latest.access != token
        ? latest.access
        : await access(baseUrl, force: true);
    response = await send(renewed).timeout(const Duration(seconds: 15));
    await _observeBlockedResponse(response);
    return response;
  }

  Future<void> _observeBlockedResponse(http.Response response) async {
    final blocked = accountBlockedFromResponse(response);
    if (blocked != null) {
      await updateBlocked(true, message: blocked.message);
    }
  }

  /// Fence refresh first, then revoke the latest pair (including any rotation
  /// that was already in flight). Never persist credentials during logout.
  Future<void> logout(Uri baseUrl, String refresh, String? accessToken) async {
    final pending = _refreshing;
    final old = session;
    _loggingOut = true;
    _rotatedDuringLogout = null;
    _generation++;
    _ended = true;
    AvailabilityAlertEvents.instance.clear();
    session = null;
    accountBlockedMessage = null;
    _refreshing = null;
    await _write(null);
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    var revokeAccess =
        _rotatedDuringLogout?['access'] as String? ??
        old?.access ??
        accessToken;
    var revokeRefresh =
        _rotatedDuringLogout?['refresh'] as String? ?? old?.refresh ?? refresh;
    _loggingOut = false;
    _rotatedDuringLogout = null;
    if (revokeAccess != null && expired(revokeAccess)) {
      try {
        final renewed = await _client
            .post(
              baseUrl.resolve('/api/auth/token/refresh/'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'refresh': revokeRefresh}),
            )
            .timeout(const Duration(seconds: 15));
        if (renewed.statusCode == 200) {
          final data = jsonDecode(renewed.body) as Map<String, dynamic>;
          revokeAccess = data['access'] as String;
          revokeRefresh = data['refresh'] as String? ?? revokeRefresh;
        }
      } catch (_) {
        /* Still attempt the existing invalidation endpoint. */
      }
    }
    await _removeInstallation(baseUrl, revokeAccess);
    await _client
        .post(
          baseUrl.resolve('/api/auth/logout/'),
          headers: {
            'Content-Type': 'application/json',
            if (revokeAccess?.isNotEmpty == true)
              'Authorization': 'Bearer $revokeAccess',
          },
          body: jsonEncode({'refresh': revokeRefresh}),
        )
        .timeout(const Duration(seconds: 15));
  }
}
