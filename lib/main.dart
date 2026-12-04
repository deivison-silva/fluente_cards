import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/links/app_links.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/speech_input.dart';
import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:fluent_cards/features/backup/data/android_backup_storage.dart';
import 'package:fluent_cards/features/phrase_assist/data/drift_phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/data/mlkit_phrase_translator.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/cards/data/drift/drift_flashcard_repository.dart';
import 'package:fluent_cards/features/notifications/data/local_review_notifier.dart';
import 'package:fluent_cards/features/profile/data/shared_prefs_profile_store.dart';
import 'package:fluent_cards/features/pronunciation/data/asset_pronunciation_lexicon.dart';
import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AssetPronunciationLexicon.registerLicense();
  AppTheme.registerFontLicense();
  // Loaded in the background from launch, so the first card already has it.
  final pronunciation = PronunciationService(AssetPronunciationLexicon.load)
    ..warmUp();

  final database = await openAppDatabase();
  final prefs = await SharedPreferences.getInstance();
  final profileStore = SharedPrefsProfileStore(prefs);
  final profile = await profileStore.load();
  final speaker = DeviceCardSpeaker();
  runApp(
    FluentCardsApp(
      repository: DriftFlashcardRepository(database),
      profileStore: profileStore,
      initialProfile: profile,
      showOnboarding: !profile.onboardingSeen,
      links: const DeviceAppLinks(),
      notifier: LocalReviewNotifier(),
      speaker: speaker,
      speechInput: DeviceSpeechInput(),
      translator: MlKitPhraseTranslator(),
      phraseMemory: DriftPhraseMemory(database),
      pronunciation: pronunciation,
      backupStorage: const AndroidBackupStorage(),
      backupSettings: SharedPrefsBackupSettingsStore(prefs),
    ),
  );

  // Looking for an English voice lists every voice of the engine (hundreds
  // on Google's) on the UI thread. Done once, after launch has settled, so
  // it never lands on the first card of a review.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Future<void>.delayed(const Duration(seconds: 1), speaker.checkVoice);
  });
}
