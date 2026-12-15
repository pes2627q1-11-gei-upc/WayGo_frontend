import '../adapters/user_info_adp.dart';
import '../entities/user_profile.dart';

class UpdateUserProfile {
  final UserInfoAdp repository;

  UpdateUserProfile(this.repository);

  Future<UserProfile> execute(
    String accessToken,
    String? name,
    String? username, {
    String? language,
  }) {
    return repository.updateProfile(
      accessToken,
      name,
      username,
      language: language,
    );
  }
}
