class AuthSession {
  const AuthSession({
    required this.access,
    required this.refresh,
    required this.userId,
    required this.isGuest,
    required this.loginMethod,
  });

  final String access;
  final String refresh;
  final dynamic userId;
  final bool isGuest;
  final String loginMethod;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : <String, dynamic>{};

    return AuthSession(
      access: json['access'] as String? ?? '',
      refresh: json['refresh'] as String? ?? '',
      userId: userMap['id'],
      isGuest: userMap['is_guest'] as bool? ?? false,
      loginMethod: userMap['login_method'] as String? ?? 'password',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'access': access,
      'refresh': refresh,
      'user': {
        'id': userId,
        'is_guest': isGuest,
        'login_method': loginMethod,
      },
    };
  }
}
