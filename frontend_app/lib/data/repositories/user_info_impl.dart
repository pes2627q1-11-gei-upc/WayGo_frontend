import 'dart:convert';

import 'session_store.dart';

import 'package:http/http.dart' as http;

import '../../domain/adapters/user_info_adp.dart';
import '../../domain/entities/user_profile.dart';

class UserInfoImpl implements UserInfoAdp {
  const UserInfoImpl({required this.baseUrl, this.client, this.sessionStore});

  final Uri baseUrl;
  final http.Client? client;
  final SessionStore? sessionStore;
  SessionStore get _session => sessionStore ?? SessionStore.instance;

  @override
  Future<UserProfile> getProfile(String accessToken) async {
    final response = await _session.authorized(
      baseUrl,
      accessToken,
      (token) => (client?.get ?? http.get)(
        baseUrl.resolve("/api/auth/profile/"),
        headers: {
          'Accept': 'application/json',
          "Authorization": 'Bearer $token',
        },
      ),
    );

    if (response.statusCode != 200) {
      throw Exception(
        "No se pudo consultar el perfil (HTTP ${response.statusCode}).",
      );
    }

    final profile = _decodeProfile(response.body);
    await _session.updateBlocked(profile.isBlocked);
    return profile;
  }

  @override
  Future<UserProfile> updateProfile(
    String accessToken,
    String? name,
    String? username, {
    String? language,
  }) async {
    final data = <String, dynamic>{};

    if (name != null) data['name'] = name;
    if (username != null) data['username'] = username;
    if (language != null && language.trim().isNotEmpty) {
      data['language'] = language.trim();
    }

    if (data.isEmpty) {
      throw ArgumentError('Debes indicar al menos un campo para actualizar.');
    }

    final response = await _session.authorized(
      baseUrl,
      accessToken,
      (token) => (client?.patch ?? http.patch)(
        baseUrl.resolve("/api/auth/profile/"),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(data),
      ),
      write: true,
    );

    if (response.statusCode != 200) {
      throw Exception(
        "No se pudo actualizar el perfil (HTTP ${response.statusCode}).",
      );
    }

    final profile = _decodeProfile(response.body);
    await _session.updateBlocked(profile.isBlocked);
    return profile;
  }

  UserProfile _decodeProfile(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException("La respuesta del perfil no es válida.");
    }

    final email = decoded['email'];
    final name = decoded['name'];
    final username = decoded['username'];
    final language = decoded['language'];
    final languageDisplay = decoded['language_display'];
    final isBlocked = decoded['is_blocked'];
    final gamification = decoded['gamification'];
    final rankData = gamification is Map<String, dynamic> ? gamification : null;
    final points = rankData?['points'];

    if (email is! String ||
        name is! String ||
        username is! String ||
        language is! String ||
        languageDisplay is! String ||
        (isBlocked != null && isBlocked is! bool)) {
      throw const FormatException(
        "La respuesta del perfil no es la manera esperada.",
      );
    }

    return UserProfile(
      email: email,
      name: name,
      username: username,
      language: language,
      languageDisplay: languageDisplay,
      isBlocked: isBlocked as bool? ?? _session.isBlocked,
      level: ProfileLevel.values.asNameMap()[rankData?['level']],
      points: points is int && points >= 0 ? points : null,
    );
  }
}
