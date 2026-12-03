import 'package:fluent_cards/features/phrase_assist/domain/phrase_translator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

/// Google ML Kit on-device translation: free, offline once the language
/// packs are downloaded, and it only runs for the second it takes to
/// translate. Every phone does its own work, so it costs nothing however
/// many people use the app.
class MlKitPhraseTranslator implements PhraseTranslator {
  MlKitPhraseTranslator({OnDeviceTranslatorModelManager? models})
    : _models = models ?? OnDeviceTranslatorModelManager();

  final OnDeviceTranslatorModelManager _models;

  late final _toEnglish = OnDeviceTranslator(
    sourceLanguage: TranslateLanguage.portuguese,
    targetLanguage: TranslateLanguage.english,
  );
  late final _toPortuguese = OnDeviceTranslator(
    sourceLanguage: TranslateLanguage.english,
    targetLanguage: TranslateLanguage.portuguese,
  );

  static final _languages = [
    TranslateLanguage.portuguese.bcpCode,
    TranslateLanguage.english.bcpCode,
  ];

  @override
  String? lastError;

  /// Keeps what went wrong, and prints it: unlike `log`, `debugPrint`
  /// reaches `adb logcat` in release builds too.
  void _fail(String what, Object error) {
    lastError = error is PlatformException
        ? [error.code, error.message].whereType<String>().join(': ')
        : '$error';
    debugPrint('FluentCards: $what failed: $error');
  }

  @override
  Future<TranslatorStatus> status() async {
    lastError = null;
    try {
      for (final language in _languages) {
        if (!await _models.isModelDownloaded(language)) {
          return TranslatorStatus.needsDownload;
        }
      }
      return TranslatorStatus.ready;
    } catch (error) {
      _fail('translator status', error);
      return TranslatorStatus.unavailable;
    }
  }

  @override
  Future<bool> download() async {
    lastError = null;
    try {
      for (final language in _languages) {
        if (await _models.isModelDownloaded(language)) continue;
        // Mobile data allowed: the user asked for it, and it is one-off.
        final ok = await _models.downloadModel(language, isWifiRequired: false);
        if (!ok) return false;
      }
      return true;
    } catch (error) {
      _fail('translator download', error);
      return false;
    }
  }

  @override
  Future<PhraseTranslation> translate(String portuguese) async {
    final english = (await _toEnglish.translateText(portuguese.trim())).trim();
    final back = (await _toPortuguese.translateText(english)).trim();
    return PhraseTranslation(english: english, backToPortuguese: back);
  }
}
