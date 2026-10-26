import '../entities/user_profile.dart';

abstract class UserInfoAdp {
  Future<UserProfile> getProfile(String accessToken);
}
