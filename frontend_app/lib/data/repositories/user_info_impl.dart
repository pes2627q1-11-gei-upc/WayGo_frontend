import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/user_info_adp.dart';
import '../../domain/entities/user_profile.dart';

class UserInfoImpl implements UserInfoAdp {
  const UserInfoImpl({required this.baseUrl});

  final Uri baseUrl;

  @override
  Future<UserProfile> getProfile(String accessToken) async {
    final response = await http.get(
      baseUrl.resolve("/api/auth/profile/"),
      headers: {
        'Accept': 'application/json',
        "Authorization": 'Bearer $accessToken',
      },
    );

    if (response.statusCode != 200) {
      throw Exception(
        "No se pudo consultar el perfil (HTTP ${response.statusCode}).",
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException("La respuesta del perfil no es válida.");
    }

    final email = decoded['email'];
    final name = decoded['name'];
    final username = decoded['username'];
    final language = decoded['language'];
    final languageDisplay = decoded['language_display'];

    if (email is! String ||
        name is! String ||
        username is! String ||
        language is! String ||
        languageDisplay is! String) {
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
    );
  }
}
