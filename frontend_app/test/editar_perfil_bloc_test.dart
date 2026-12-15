import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/domain/adapters/user_info_adp.dart';
import 'package:waygo/domain/entities/user_profile.dart';
import 'package:waygo/domain/usecases/update_user_profile.dart';
import 'package:waygo/ui/controllers/editar_perfil_bloc.dart';

class FakeAdapter implements UserInfoAdp {
  @override
  Future<UserProfile> getProfile(String accessToken) async => throw UnimplementedError();

  @override
  Future<UserProfile> updateProfile(String accessToken, String? name, String? username, {String? language}) async {
    return const UserProfile(
      email: 'test@example.com',
      name: 'Updated Name',
      username: 'updated_user',
      language: 'es',
      languageDisplay: 'Español',
    );
  }
}

void main() {
  const profile = UserProfile(
    email: 'test@example.com',
    name: 'Old Name',
    username: 'old_user',
    language: 'es',
    languageDisplay: 'Español',
  );

  test('EditarPerfilBloc notica cambios y guarda con éxito', () async {
    final updateUserProfile = UpdateUserProfile(FakeAdapter());
    final bloc = EditarPerfilBloc(updateUserProfile, profile);

    expect(bloc.isLoading, isFalse);
    final success = await bloc.saveProfile('token_123', 'Updated Name', 'updated_user');
    expect(success, isTrue);
    expect(bloc.updatedProfile?.name, 'Updated Name');
    bloc.dispose();
  });
}
