import '../models/auth_session.dart';

export 'auth_register.dart' show AuthApiException;

abstract class AuthLogin {
  Future<AuthSession> login({
    required String identifier,
    required String password,
  });

  Future<AuthSession> loginWithGoogle({
    required String idToken,
  });

  Future<void> logout({
    required String refreshToken,
    String? accessToken,
  });
}
