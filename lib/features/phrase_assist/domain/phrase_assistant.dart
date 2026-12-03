import 'package:fluent_cards/features/phrase_assist/domain/informal_portuguese.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_key.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_translator.dart';

enum SuggestionOrigin {
  /// The user's own correction, saved earlier.
  memory,

  /// The on-device translator.
  machine,
}

/// English proposed for a Portuguese phrase, with what the user needs to
/// judge it.
class PhraseSuggestion {
  const PhraseSuggestion({
    required this.portuguese,
    required this.normalized,
    required this.english,
    required this.origin,
    this.backToPortuguese,
    this.saved,
    this.related = const [],
  });

  /// What the user said or typed.
  final String portuguese;

  /// How it was understood (standard Portuguese sent to the translator).
  final NormalizedPhrase normalized;
  final String english;
  final SuggestionOrigin origin;

  /// Machine only: the English translated back, to check the meaning.
  final String? backToPortuguese;

  /// Memory only: the correction this came from.
  final PhraseCorrection? saved;

  /// Earlier corrections of expressions found inside this phrase ("estou de
  /// boa" inside "hoje estou de boa"), shown as hints.
  final List<PhraseCorrection> related;

  /// The round trip came back with the same words: the meaning held.
  bool get meaningConfirmed {
    final back = backToPortuguese;
    if (back == null) return false;
    return samePhrase(back, normalized.text) || samePhrase(back, portuguese);
  }
}

enum LearnOutcome {
  /// Nothing to learn: the suggestion was kept as it was.
  none,

  /// A new correction was saved.
  learned,

  /// An existing correction got the user's new English.
  updated,
}

/// Turns Portuguese into a card's English: the user's own corrections
/// first, then informal Portuguese normalised and translated on the phone.
/// Learns from what the user fixes before saving the card.
class PhraseAssistant {
  PhraseAssistant({
    required this.translator,
    required this.memory,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final PhraseTranslator translator;
  final PhraseMemory memory;
  final DateTime Function() _clock;

  /// How many hints of related corrections to show at most.
  static const maxRelated = 3;

  /// The user's saved English for [portuguese], if they fixed this phrase
  /// before. Needs no translation pack.
  Future<PhraseSuggestion?> recall(String portuguese) async {
    final normalized = InformalPortuguese.normalize(portuguese.trim());
    final key = phraseKey(normalized.text);
    final saved = await memory.find(key);
    if (saved == null) return null;
    return PhraseSuggestion(
      portuguese: portuguese.trim(),
      normalized: normalized,
      english: saved.english,
      origin: SuggestionOrigin.memory,
      saved: saved,
      related: await _related(key),
    );
  }

  /// Machine translation of the standard form of [portuguese]. The
  /// translator must be ready (see [PhraseTranslator.status]).
  Future<PhraseSuggestion> translate(String portuguese) async {
    final normalized = InformalPortuguese.normalize(portuguese.trim());
    final translation = await translator.translate(normalized.text);
    final key = phraseKey(normalized.text);
    return PhraseSuggestion(
      portuguese: portuguese.trim(),
      normalized: normalized,
      english: translation.english,
      origin: SuggestionOrigin.machine,
      backToPortuguese: translation.backToPortuguese,
      saved: await memory.find(key),
      related: await _related(key),
    );
  }

  /// Remembers the English the user kept for [suggestion] when it differs
  /// from what was suggested (case and punctuation aside), so the same
  /// phrase gets it next time.
  Future<LearnOutcome> learn(
    PhraseSuggestion suggestion, {
    required String finalEnglish,
  }) async {
    final english = finalEnglish.trim();
    if (english.isEmpty || samePhrase(english, suggestion.english)) {
      return LearnOutcome.none;
    }
    final existing =
        suggestion.saved ??
        await memory.find(phraseKey(suggestion.normalized.text));
    if (existing != null && samePhrase(english, existing.english)) {
      // Went back to the version already saved.
      return LearnOutcome.none;
    }

    final now = _clock();
    if (existing != null) {
      await memory.save(existing.copyWith(english: english, updatedAt: now));
      return LearnOutcome.updated;
    }
    await memory.save(
      PhraseCorrection.create(
        portuguese: suggestion.portuguese,
        english: english,
        machineEnglish: suggestion.origin == SuggestionOrigin.machine
            ? suggestion.english
            : null,
        updatedAt: now,
      ),
    );
    return LearnOutcome.learned;
  }

  /// Gives a saved correction new English (from the corrections screen).
  /// Returns the stored correction, unchanged when [english] is blank or
  /// the same.
  Future<PhraseCorrection> edit(
    PhraseCorrection correction,
    String english,
  ) async {
    final trimmed = english.trim();
    if (trimmed.isEmpty || trimmed == correction.english) return correction;
    final updated = correction.copyWith(english: trimmed, updatedAt: _clock());
    await memory.save(updated);
    return updated;
  }

  /// Forgets a correction; translations of that phrase go back to the
  /// machine. Put it back with [restore].
  Future<void> forget(PhraseCorrection correction) =>
      memory.delete(correction.key);

  Future<void> restore(PhraseCorrection correction) => memory.save(correction);

  Future<List<PhraseCorrection>> _related(String key) async {
    final related = [
      for (final correction in await memory.all())
        // Expressions (2+ words) inside this phrase, not the phrase itself.
        if (correction.key != key &&
            correction.key.contains(' ') &&
            keyContains(key, correction.key))
          correction,
    ]..sort((a, b) => b.key.length.compareTo(a.key.length));
    return related.take(maxRelated).toList(growable: false);
  }
}
