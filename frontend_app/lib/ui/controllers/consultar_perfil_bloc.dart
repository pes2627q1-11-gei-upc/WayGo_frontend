import 'package:flutter/foundation.dart';

import '../../domain/entities/user_profile.dart';
import '../../domain/usecases/get_user_profile.dart';

class ConsultarPerfilBloc extends ChangeNotifier {
  ConsultarPerfilBloc(this.getUserProfile);

  final GetUserProfile getUserProfile;

  bool isLoading = false;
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
}
