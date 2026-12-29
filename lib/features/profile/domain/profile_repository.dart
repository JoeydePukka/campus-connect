import '../../../shared/models/content.dart';
import '../../../shared/models/person.dart';

class Profile {
  const Profile({required this.person, required this.biography});
  final Person person;
  final UserContent biography;
}

abstract interface class ProfileRepository {
  Future<Profile> fetchProfile(String userId);
  Future<void> updateBiography(String text);
}
