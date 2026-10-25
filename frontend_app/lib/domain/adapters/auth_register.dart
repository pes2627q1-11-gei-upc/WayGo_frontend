abstract class AuthRegister {
  Future<void> registerUser({
    required String name,
    required String username,
    required String email,
    required String password,
  });

  Future<String> verifyCode({
    required String email,
    required String code,
  });
}
