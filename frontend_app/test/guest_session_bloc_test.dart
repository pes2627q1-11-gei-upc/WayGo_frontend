import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/auth_guest.dart';
import 'package:waygo/ui/controllers/guest_sesion_bloc.dart';

class AuthGuestFalso implements AuthGuest {
  @override
  Future<String> createGuestSession() async {
    return 'token-falso';
  }
}

void main() {
  test('el BLoC recibe el token invitado', () async {
    final bloc = GuestSessionBloc(AuthGuestFalso());

    try {
      final token = await bloc.continueAsGuest();

      if (token != 'token-falso') {
        fail('El BLoC no devolvió el token esperado');
      }
    } finally {
      bloc.dispose();
    }
  });
}
