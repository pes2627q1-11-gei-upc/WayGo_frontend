import 'package:flutter/foundation.dart';

import '../../domain/adapters/auth_register.dart';

class RegisterBloc extends ChangeNotifier {
  RegisterBloc(this.authRegister);

  final AuthRegister authRegister;

  bool isLoading = false;
  String? errorMessage;

  Future<bool> register({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await authRegister.registerUser(
        name: name,
        username: username,
        email: email,
        password: password,
      );
      return true;
    } catch (error) {
      errorMessage = 'No se pudo realizar el registro. Inténtalo de nuevo.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> verifyCode({
    required String email,
    required String code,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      return await authRegister.verifyCode(
        email: email,
        code: code,
      );
    } catch (error) {
      errorMessage = 'Código de verificación inválido o expirado.';
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
