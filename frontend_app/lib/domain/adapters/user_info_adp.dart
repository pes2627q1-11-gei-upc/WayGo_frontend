import '../entities/user_profile.dart';

abstract class UserInfoAdp {
  Future<UserProfile> getProfile(String accessToken);

  Future<UserProfile> updateProfile(
    String accessToken,
    String? name,
    String? username, {
    String? language,
  });
}
