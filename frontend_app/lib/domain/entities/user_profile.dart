enum ProfileLevel {
  iron(0),
  bronze(100),
  silver(400),
  gold(1000),
  platinum(2500);

  const ProfileLevel(this.minimumPoints);

  final int minimumPoints;

  ProfileLevel? get next =>
      index + 1 < values.length ? values[index + 1] : null;
}

/// Datos del perfil de un usuario registrado.
///
/// Representa los campos que devuelve `GET /api/auth/profile/`.
class UserProfile {
  const UserProfile({
    required this.email,
    required this.name,
    required this.username,
    required this.language,
    required this.languageDisplay,
    this.isBlocked = false,
    this.level,
    this.points,
  });

  final String email;
  final String name;
  final String username;
  final String language;
  final String languageDisplay;
  final bool isBlocked;
  final ProfileLevel? level;
  final int? points;
}
