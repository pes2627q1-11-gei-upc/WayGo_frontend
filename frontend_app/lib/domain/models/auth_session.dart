class AuthSession {
  const AuthSession({
    required this.access,
    required this.refresh,
    required this.userId,
    required this.isGuest,
    required this.loginMethod,
    this.isBlocked = false,
  });

  final String access;
  final String refresh;
  final dynamic userId;
  final bool isGuest;
  final String loginMethod;
  final bool isBlocked;

  AuthSession copyWith({
    String? access,
    String? refresh,
    dynamic userId,
    bool? isGuest,
    String? loginMethod,
    bool? isBlocked,
  }) => AuthSession(
    access: access ?? this.access,
    refresh: refresh ?? this.refresh,
    userId: userId ?? this.userId,
    isGuest: isGuest ?? this.isGuest,
    loginMethod: loginMethod ?? this.loginMethod,
    isBlocked: isBlocked ?? this.isBlocked,
  );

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
      isBlocked:
          userMap['is_blocked'] as bool? ??
          json['is_blocked'] as bool? ??
          false,
    );
  }

  Map<String, dynamic> toJson() => {
    'access': access,
    'refresh': refresh,
    'is_blocked': isBlocked,
    'user': {
      'id': userId,
      'is_guest': isGuest,
      'login_method': loginMethod,
      'is_blocked': isBlocked,
    },
  };
}
