import 'package:flutter/foundation.dart';

import '../../domain/adapters/auth_guest.dart';

class GuestSessionBloc extends ChangeNotifier {
  GuestSessionBloc(this.authGuest);

  final AuthGuest authGuest;

  bool isLoading = false;
  String? errorMessage;

  Future<String?> continueAsGuest() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      return await authGuest.createGuestSession();
    } catch (error) {
      errorMessage = 'No se pudo iniciar la sesión invitada. Por favor, inténtalo de nuevo!';
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
