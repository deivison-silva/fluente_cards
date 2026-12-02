import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/domain/profile_store.dart';

class InMemoryProfileStore implements ProfileStore {
  InMemoryProfileStore([this._settings = const ProfileSettings()]);

  ProfileSettings _settings;

  @override
  Future<ProfileSettings> load() async => _settings;

  @override
  Future<void> save(ProfileSettings settings) async => _settings = settings;
}
