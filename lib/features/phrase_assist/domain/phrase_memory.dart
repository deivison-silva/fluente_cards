import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/phrase_assist/domain/informal_portuguese.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_key.dart';

/// The user's own English for a Portuguese phrase, learned when they fixed
/// a machine translation before saving a card.
class PhraseCorrection extends Equatable {
  const PhraseCorrection({
    required this.key,
    required this.portuguese,
    required this.english,
    required this.updatedAt,
    this.machineEnglish,
  });

  factory PhraseCorrection.create({
    required String portuguese,
    required String english,
    required DateTime updatedAt,
    String? machineEnglish,
  }) => PhraseCorrection(
    key: keyFor(portuguese),
    portuguese: portuguese.trim(),
    english: english.trim(),
    machineEnglish: machineEnglish?.trim(),
    updatedAt: updatedAt,
  );

  /// Lookup key of a Portuguese phrase: its standard form, compared without
  /// case, accents or punctuation. "Tô de boa!" and "estou de boa" share it.
  static String keyFor(String portuguese) =>
      phraseKey(InformalPortuguese.normalize(portuguese).text);

  final String key;

  /// What the user said, as they said it.
  final String portuguese;
  final String english;

  /// What the translator had suggested, kept to show what was fixed.
  final String? machineEnglish;
  final DateTime updatedAt;

  PhraseCorrection copyWith({String? english, DateTime? updatedAt}) =>
      PhraseCorrection(
        key: key,
        portuguese: portuguese,
        english: english ?? this.english,
        machineEnglish: machineEnglish,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  List<Object?> get props => [
    key,
    portuguese,
    english,
    machineEnglish,
    updatedAt,
  ];
}

/// The user's glossary of corrections, kept on the device.
abstract interface class PhraseMemory {
  Future<PhraseCorrection?> find(String key);

  /// Every correction, most recently updated first.
  Future<List<PhraseCorrection>> all();

  /// Inserts or replaces the correction with the same key.
  Future<void> save(PhraseCorrection correction);

  Future<void> delete(String key);

  /// Adds corrections from a backup. Per key the most recently updated one
  /// wins, so importing the same backup twice changes nothing. Returns how
  /// many were added or replaced.
  Future<int> merge(List<PhraseCorrection> corrections);
}

/// [PhraseMemory] kept in memory (tests; lost when the app closes).
class InMemoryPhraseMemory implements PhraseMemory {
  InMemoryPhraseMemory([Iterable<PhraseCorrection> seed = const []])
    : _byKey = {for (final c in seed) c.key: c};

  final Map<String, PhraseCorrection> _byKey;

  @override
  Future<PhraseCorrection?> find(String key) async => _byKey[key];

  @override
  Future<List<PhraseCorrection>> all() async =>
      _byKey.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  @override
  Future<void> save(PhraseCorrection correction) async =>
      _byKey[correction.key] = correction;

  @override
  Future<void> delete(String key) async => _byKey.remove(key);

  @override
  Future<int> merge(List<PhraseCorrection> corrections) async {
    var changed = 0;
    for (final incoming in corrections) {
      final current = _byKey[incoming.key];
      if (current == null || incoming.updatedAt.isAfter(current.updatedAt)) {
        _byKey[incoming.key] = incoming;
        changed++;
      }
    }
    return changed;
  }
}
