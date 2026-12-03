import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/cards/data/drift/drift_flashcard_repository.dart';
import 'package:fluent_cards/features/notifications/data/local_review_notifier.dart';
import 'package:fluent_cards/features/profile/data/shared_prefs_profile_store.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final database = await openAppDatabase();
  final profileStore = SharedPrefsProfileStore(
    await SharedPreferences.getInstance(),
  );
  runApp(
    FluentCardsApp(
      repository: DriftFlashcardRepository(database),
      profileStore: profileStore,
      initialProfile: await profileStore.load(),
      notifier: LocalReviewNotifier(),
      speaker: DeviceCardSpeaker(),
    ),
  );
}
