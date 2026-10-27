class AuthApiException implements Exception {
  const AuthApiException(this.message, {this.fieldErrors, this.statusCode});

  final String message;
  final Map<String, String>? fieldErrors;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract class AuthRegister {
  Future<void> registerUser({
    required String name,
    required String username,
    required String email,
    required String password,
  });

  Future<void> verifyEmail({
    required String email,
    required String code,
  });

  Future<void> resendCode({
    required String email,
  });
}
