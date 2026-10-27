import 'package:flutter/foundation.dart';

import '../../domain/entities/user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';

class EditarPerfilBloc extends ChangeNotifier {
  EditarPerfilBloc(this.updateUserProfile, this.profile);

  final UpdateUserProfile updateUserProfile;
  final UserProfile profile;

  bool isLoading = false;
  String? errorMessage;
  UserProfile? updatedProfile;

  Future<bool> saveProfile(
    String? accessToken,
    String name,
    String username,
  ) async {
    errorMessage = null;
    updatedProfile = null;

    if (accessToken == null || accessToken.trim().isEmpty) {
      errorMessage =
          'Inicia sesión con una cuenta registrada para guardar los cambios.';
      notifyListeners();
      return false;
    }

    final trimmedName = name.trim();
    final trimmedUsername = username.trim();

    final updatedName = trimmedName == profile.name ? null : trimmedName;
    final updatedUsername = trimmedUsername == profile.username
        ? null
        : trimmedUsername;

    if (updatedName == null && updatedUsername == null) {
      errorMessage = 'No has cambiado ningún dato.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    notifyListeners();

    try {
      updatedProfile = await updateUserProfile.execute(
        accessToken,
        updatedName,
        updatedUsername,
      );
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
