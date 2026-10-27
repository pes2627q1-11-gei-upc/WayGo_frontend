import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/adapters/auth_login.dart';
import '../../domain/models/auth_session.dart';

const String kGoogleWebClientId =
    '913910996327-sg3us9fo8go86lnd4i5c7q4mfjpdopk1.apps.googleusercontent.com';

class LoginBloc extends ChangeNotifier {
  LoginBloc(this.authLogin);

  final AuthLogin authLogin;

  bool isLoading = false;
  String? errorMessage;
  Map<String, String> fieldErrors = {};
  AuthSession? currentSession;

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

  Future<AuthSession?> login({
    required String identifier,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    fieldErrors.clear();
    notifyListeners();

    try {
      final session = await authLogin.login(
        identifier: identifier,
        password: password,
      );
      currentSession = session;
      return session;
    } on AuthApiException catch (error) {
      errorMessage = error.message;
      if (error.fieldErrors != null) {
        fieldErrors = Map.from(error.fieldErrors!);
      }
      return null;
    } catch (error) {
      errorMessage = 'No se pudo iniciar sesión. Inténtalo de nuevo.';
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<AuthSession?> loginWithGoogle({String? serverClientId}) async {
    isLoading = true;
    errorMessage = null;
    fieldErrors.clear();
    notifyListeners();

    final clientId = serverClientId ?? kGoogleWebClientId;

    if (clientId.contains('....') || clientId.contains('YOUR_CLIENT_ID')) {
      errorMessage = 'Falta reemplazar el Client ID Web real de Google Cloud en kGoogleWebClientId.';
      isLoading = false;
      notifyListeners();
      return null;
    }

    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: clientId,
        scopes: ['email', 'profile'],
      );

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        // El usuario canceló la selección de cuenta
        return null;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null || idToken.isEmpty) {
        errorMessage = 'No se pudo obtener el ID Token de Google.';
        return null;
      }

      final session = await authLogin.loginWithGoogle(idToken: idToken);
      currentSession = session;
      return session;
    } on AuthApiException catch (error) {
      errorMessage = error.message;
      return null;
    } catch (error) {
      debugPrint('[LoginBloc] Error en loginWithGoogle: $error');
      final errStr = error.toString();
      if (errStr.contains('10') || errStr.contains('sign_in_failed')) {
        errorMessage =
            'Error 10 de Google Sign-In (ApiException 10): Es necesario registrar el SHA-1 de debug en Google Cloud Console para el paquete com.example.waygo.';
      } else {
        errorMessage = 'Ocurrió un error al iniciar sesión con Google ($error).';
      }
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
