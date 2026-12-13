enum ProfileLevel { iron, bronze, silver, gold, platinum }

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
  });

  final String email;
  final String name;
  final String username;
  final String language;
  final String languageDisplay;
  final bool isBlocked;
  final ProfileLevel? level;
}
