import 'package:flutter/foundation.dart';

import '../../data/repositories/auth_login_impl.dart';
import '../../domain/adapters/auth_login.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/usecases/get_user_profile.dart';

class ConsultarPerfilBloc extends ChangeNotifier {
  ConsultarPerfilBloc(this.getUserProfile, [this.authLogin]);

  final GetUserProfile getUserProfile;
  final AuthLogin? authLogin;

  bool isLoading = false;
  bool isLoggingOut = false;
  String? errorMessage;
  UserProfile? profile;

  Future<void> loadProfile(String? accessToken) async {
    profile = null;
    errorMessage = null;

    if (accessToken == null || accessToken.trim().isEmpty) {
      errorMessage =
          'Inicia sesión con una cuenta registrada para consultar tu perfil.';
      notifyListeners();
      return;
    }

    isLoading = true;
    notifyListeners();

    try {
      profile = await getUserProfile.execute(accessToken);
    } catch (_) {
      errorMessage = 'No se pudo consultar el perfil. Comprueba la conexión e inténtalo de nuevo.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void setProfile(UserProfile updated) {
    profile = updated;
    notifyListeners();
  }

  Future<bool> logout({
    required String? refreshToken,
    required String? accessToken,
    required Uri? baseUrl,
  }) async {
    if (isLoggingOut) return false;

    isLoggingOut = true;
    errorMessage = null;
    notifyListeners();

    try {
      final authRepo = authLogin ??
          AuthLoginImpl(
            baseUrl: baseUrl ??
                Uri.parse(
                  const String.fromEnvironment(
                    'WAYGO_API_BASE_URL',
                    defaultValue: 'http://localhost:8080',
                  ),
                ),
          );

      if (refreshToken != null && refreshToken.trim().isNotEmpty) {
        await authRepo.logout(
          refreshToken: refreshToken,
          accessToken: accessToken,
        );
      }
    } catch (e) {
      debugPrint('[ConsultarPerfilBloc] Error durante el logout: $e');
    } finally {
      isLoggingOut = false;
      profile = null;
      notifyListeners();
    }
    return true;
  }
}
