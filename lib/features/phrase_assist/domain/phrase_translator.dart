/// Whether Portuguese → English translation can run right now.
enum TranslatorStatus {
  ready,

  /// The language packs (~30 MB each) still have to be downloaded, once.
  needsDownload,

  /// Translation is not available on this phone.
  unavailable,
}

/// A Portuguese phrase turned into a card: the English front, plus the
/// English translated back to Portuguese, so the user can check that the
/// meaning survived.
class PhraseTranslation {
  const PhraseTranslation({
    required this.english,
    required this.backToPortuguese,
  });

  final String english;
  final String backToPortuguese;
}

/// Turns what the user said in Portuguese into an English phrase.
///
/// Today it runs on the phone (free, offline); a cloud generator could be
/// plugged in behind the same interface later.
abstract interface class PhraseTranslator {
  Future<TranslatorStatus> status();

  /// Downloads what [status] reported missing. Returns `false` on failure
  /// (usually no connection).
  Future<bool> download();

  /// Throws when the translation fails; check [status] first.
  Future<PhraseTranslation> translate(String portuguese);

  /// Why the last [status] or [download] failed, to show the user; `null`
  /// when it did not fail or there is nothing useful to say.
  String? get lastError;
}

/// Translator that is never available (tests, unsupported platforms).
class UnavailablePhraseTranslator implements PhraseTranslator {
  const UnavailablePhraseTranslator();

  @override
  Future<TranslatorStatus> status() async => TranslatorStatus.unavailable;

  @override
  Future<bool> download() async => false;

  @override
  String? get lastError => null;

  @override
  Future<PhraseTranslation> translate(String portuguese) =>
      throw UnsupportedError('Translation unavailable');
}
