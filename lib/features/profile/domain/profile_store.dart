import 'package:fluent_cards/features/profile/domain/profile_settings.dart';

abstract interface class ProfileStore {
  Future<ProfileSettings> load();

  Future<void> save(ProfileSettings settings);
}
