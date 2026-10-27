import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/user_info_adp.dart';
import 'package:waygo/domain/entities/user_profile.dart';
import 'package:waygo/domain/usecases/get_user_profile.dart';
import 'package:waygo/ui/controllers/consultar_perfil_bloc.dart';

class UserInfoFalso implements UserInfoAdp {
  UserInfoFalso({this.debeFallar = false});

  final bool debeFallar;
  String? tokenRecibido;
  int llamadas = 0;

  @override
  Future<UserProfile> getProfile(String accessToken) async {
    llamadas++;
    tokenRecibido = accessToken;

    if (debeFallar) {
      throw Exception('Error falso');
    }

    return const UserProfile(
      email: 'waygo@gmail.com',
      name: 'WayGo Demo',
      username: 'waygo_demo',
      language: 'es',
      languageDisplay: 'Español',
    );
  }

  @override
  Future<UserProfile> updateProfile(
    String accessToken,
    String? name,
    String? username,
  ) async {
    return getProfile(accessToken);
  }
}

void main() {
  test('el BLoC recibe el perfil del usuario', () async {
    final userInfo = UserInfoFalso();
    final bloc = ConsultarPerfilBloc(GetUserProfile(userInfo));

    try {
      await bloc.loadProfile('token-falso');

      if (bloc.profile == null || bloc.profile!.name != 'WayGo Demo') {
        fail('El BLoC no recibió el perfil esperado');
      }

      if (userInfo.tokenRecibido != 'token-falso') {
        fail('El BLoC no envió el token esperado');
      }

      if (bloc.isLoading) {
        fail('El BLoC debería haber terminado de cargar');
      }
    } finally {
      bloc.dispose();
    }
  });

  test('el BLoC muestra un error si falla la consulta', () async {
    final userInfo = UserInfoFalso(debeFallar: true);
    final bloc = ConsultarPerfilBloc(GetUserProfile(userInfo));

    try {
      await bloc.loadProfile('token-falso');

      if (bloc.errorMessage == null) {
        fail('El BLoC debería mostrar un mensaje de error');
      }

      if (bloc.profile != null) {
        fail('El BLoC no debería tener un perfil si la consulta falla');
      }

      if (bloc.isLoading) {
        fail('El BLoC debería haber terminado de cargar');
      }
    } finally {
      bloc.dispose();
    }
  });

  test('el BLoC no consulta el perfil si no recibe un token', () async {
    final userInfo = UserInfoFalso();
    final bloc = ConsultarPerfilBloc(GetUserProfile(userInfo));

    try {
      await bloc.loadProfile(null);

      if (userInfo.llamadas != 0) {
        fail('No debería consultar el perfil sin un token');
      }

      if (bloc.errorMessage == null) {
        fail('El BLoC debería explicar que hace falta iniciar sesión');
      }
    } finally {
      bloc.dispose();
    }
  });
}
