import '../adapters/user_info_adp.dart';
import '../entities/user_profile.dart';

class GetUserProfile {
  final UserInfoAdp repository;

  GetUserProfile(this.repository);

  Future<UserProfile> execute(String accessToken) {
    return repository.getProfile(accessToken);
  }
}
