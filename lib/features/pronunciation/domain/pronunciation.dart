import 'package:fluent_cards/features/pronunciation/domain/arpabet.dart';
import 'package:fluent_cards/features/pronunciation/domain/connected_speech.dart';

export 'package:fluent_cards/features/pronunciation/domain/connected_speech.dart'
    show SpeechTip;

/// Word → ARPAbet phones (e.g. `tired` → `T AY1 ER0 D`).
abstract interface class PronunciationLexicon {
  /// [word] in lower case; `null` when the word is unknown.
  String? phonesOf(String word);
}

class MapPronunciationLexicon implements PronunciationLexicon {
  const MapPronunciationLexicon(this.entries);

  final Map<String, String> entries;

  @override
  String? phonesOf(String word) => entries[word];
}

/// How an English phrase sounds, in two notations.
class Pronunciation {
  const Pronunciation({
    required this.ipa,
    required this.reading,
    required this.unknownWords,
    required this.knownWordCount,
    this.tips = const [],
  });

  /// IPA without the slashes: "aɪ æm ˈtaɪɚd".
  final String ipa;

  /// Approximate reading for Brazilians: "ái ém TÁI-ârd".
  final String reading;

  /// Words the dictionary does not have (names, jargon), left as written
  /// in [ipa] and [reading].
  final List<String> unknownWords;

  /// Words that were transcribed.
  final int knownWordCount;

  /// How parts of the phrase sound at natural speed ("want to" →
  /// "wanna"); empty when nothing changes.
  final List<SpeechTip> tips;

  /// Nothing in the phrase could be transcribed.
  bool get isEmpty => knownWordCount == 0;
}

/// Function words said in their short form in the middle of a phrase
/// ("going to" → /tə/), as people really speak; at the end of a phrase they
/// keep the full form ("where are you from?").
const _weakForms = {
  'a': 'AH0',
  'an': 'AH0 N',
  'and': 'AH0 N D',
  'are': 'ER0',
  'as': 'AH0 Z',
  'at': 'AH0 T',
  'but': 'B AH0 T',
  'can': 'K AH0 N',
  'for': 'F ER0',
  'from': 'F R AH0 M',
  'of': 'AH0 V',
  'than': 'DH AH0 N',
  'them': 'DH AH0 M',
  'to': 'T AH0',
  'was': 'W AH0 Z',
  'were': 'W ER0',
  'your': 'Y ER0',
};

final _word = RegExp(r"[A-Za-z]+(?:'[A-Za-z]+)*");

/// Transcribes [english] word by word with [lexicon].
Pronunciation transcribe(String english, PronunciationLexicon lexicon) {
  final text = english.replaceAll('’', "'");
  final matches = _word.allMatches(text).toList();
  final ipa = <String>[];
  final reading = <String>[];
  final unknown = <String>[];
  final spoken = <SpokenWord>[];

  for (var i = 0; i < matches.length; i++) {
    final match = matches[i];
    final written = match.group(0)!;
    final word = written.toLowerCase();
    final next = i + 1 < matches.length ? matches[i + 1] : null;
    // Last word of the phrase, or right before . , ? ! and the like.
    final endsPhrase =
        next == null ||
        RegExp(r'[.,;:?!]').hasMatch(text.substring(match.end, next.start));

    var phones = _phonesOf(word, lexicon);
    if (phones == null) {
      unknown.add(written);
      ipa.add(written);
      reading.add(written);
      spoken.add(SpokenWord(written, null, endsPhrase: endsPhrase));
      continue;
    }
    if (!endsPhrase && matches.length > 1) {
      final nextPhones = _phonesOf(next.group(0)!.toLowerCase(), lexicon);
      final beforeVowel =
          nextPhones != null && parsePhones(nextPhones).first.isVowel;
      phones = switch (word) {
        // "the apple" /ði/, "to eat" /tu/.
        'the' => beforeVowel ? 'DH IY0' : 'DH AH0',
        'to' when beforeVowel => 'T UW0',
        'a' when beforeVowel => phones,
        _ => _weakForms[word] ?? phones,
      };
    }
    final parsed = parsePhones(phones);
    ipa.add(toIpa(parsed));
    reading.add(toBrazilianReading(parsed));
    spoken.add(SpokenWord(written, parsed, endsPhrase: endsPhrase));
  }

  return Pronunciation(
    ipa: ipa.join(' '),
    reading: reading.join(' '),
    unknownWords: unknown,
    knownWordCount: matches.length - unknown.length,
    tips: findConnectedSpeech(spoken),
  );
}

/// The dictionary's phones, falling back to the word plus "'s" when only
/// the bare word is listed ("user's").
String? _phonesOf(String word, PronunciationLexicon lexicon) {
  final direct = lexicon.phonesOf(word);
  if (direct != null || !word.endsWith("'s")) return direct;
  final stem = lexicon.phonesOf(word.substring(0, word.length - 2));
  if (stem == null) return null;
  final last = parsePhones(stem).last.symbol;
  final suffix = switch (last) {
    'S' || 'Z' || 'SH' || 'ZH' || 'CH' || 'JH' => 'IH0 Z',
    'P' || 'T' || 'K' || 'F' || 'TH' => 'S',
    _ => 'Z',
  };
  return '$stem $suffix';
}

/// Transcribes phrases once the dictionary is loaded. The dictionary is
/// read on first use (or by [warmUp]) and kept for the app's lifetime.
class PronunciationService {
  PronunciationService(this._load);

  /// No dictionary: every phrase gives `null` (tests).
  PronunciationService.unavailable() : _load = null;

  final Future<PronunciationLexicon> Function()? _load;
  Future<PronunciationLexicon?>? _lexicon;
  final _cache = <String, Pronunciation?>{};

  /// Starts loading the dictionary ahead of the first card.
  void warmUp() => _lexiconFuture();

  Future<PronunciationLexicon?> _lexiconFuture() => _lexicon ??= _load == null
      ? Future.value()
      : _load().then<PronunciationLexicon?>(
          (lexicon) => lexicon,
          // Without the dictionary the cards still work, just without it.
          onError: (Object _) => null,
        );

  /// Already transcribed (or known to fail): answers without waiting.
  Pronunciation? cached(String english) => _cache[english.trim()];

  /// `null` when there is no dictionary or no word of [english] is in it.
  Future<Pronunciation?> of(String english) async {
    final key = english.trim();
    if (_cache.containsKey(key)) return _cache[key];
    final lexicon = await _lexiconFuture();
    if (lexicon == null || key.isEmpty) return null;
    final result = transcribe(key, lexicon);
    if (_cache.length > 500) _cache.clear();
    return _cache[key] = result.isEmpty ? null : result;
  }
}
