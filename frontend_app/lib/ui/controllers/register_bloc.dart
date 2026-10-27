import 'package:flutter/foundation.dart';

import '../../domain/adapters/auth_register.dart';

class RegisterBloc extends ChangeNotifier {
  RegisterBloc(this.authRegister);

  final AuthRegister authRegister;

  bool isLoading = false;
  String? errorMessage;
  Map<String, String> fieldErrors = {};

  void clearFieldError(String fieldName) {
    if (fieldErrors.containsKey(fieldName)) {
      fieldErrors.remove(fieldName);
      notifyListeners();
    }
  }

  void setFieldErrors(Map<String, String> errors) {
    fieldErrors = Map.from(errors);
    notifyListeners();
  }

  void clearAllErrors() {
    errorMessage = null;
    fieldErrors.clear();
    notifyListeners();
  }

  Future<bool> register({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    fieldErrors.clear();
    notifyListeners();

    try {
      await authRegister.registerUser(
        name: name,
        username: username,
        email: email,
        password: password,
      );
      return true;
    } on AuthApiException catch (error) {
      errorMessage = error.message;
      if (error.fieldErrors != null) {
        fieldErrors = Map.from(error.fieldErrors!);
      }
      return false;
    } catch (error) {
      errorMessage = 'No se pudo realizar el registro. Inténtalo de nuevo.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> verifyEmail({
    required String email,
    required String code,
  }) async {
    isLoading = true;
    errorMessage = null;
    fieldErrors.clear();
    notifyListeners();

    try {
      await authRegister.verifyEmail(
        email: email,
        code: code,
      );
      return true;
    } on AuthApiException catch (error) {
      errorMessage = error.message;
      if (error.fieldErrors != null) {
        fieldErrors = Map.from(error.fieldErrors!);
      }
      return false;
    } catch (error) {
      errorMessage = 'Código de verificación incorrecto o caducado.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resendCode({
    required String email,
  }) async {
    isLoading = true;
    errorMessage = null;
    fieldErrors.clear();
    notifyListeners();

    try {
      await authRegister.resendCode(email: email);
      return true;
    } on AuthApiException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (error) {
      errorMessage = 'No se pudo reenviar el código de verificación.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
