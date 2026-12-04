/// Grammar slips that Portuguese → English translation makes often (the
/// on-device translator, and learners too), caught with a few narrow rules.
///
/// The translated-back Portuguese only checks the meaning: "Você pode me
/// explicar como funciona?" comes back the same from both "how it works"
/// and "how does it work". These rules cover what that check cannot see.
/// They only flag patterns that are wrong in standard English, so a hint is
/// rare and worth reading; they never rewrite the phrase.
library;

enum EnglishHintKind {
  /// "Can you tell me where is the station?" → "where the station is".
  indirectQuestion,

  /// "Is raining." → "It is raining."
  missingSubject,

  /// "I have 30 years." → "I am 30 (years old)."
  ageWithHave,
}

class EnglishHint {
  const EnglishHint(this.kind, this.excerpt);

  final EnglishHintKind kind;

  /// The words of the phrase the hint is about, as written.
  final String excerpt;

  /// What is wrong and how it is said, in Portuguese.
  String get message => switch (kind) {
    EnglishHintKind.indirectQuestion =>
      'Pergunta dentro de outra frase fica na ordem de afirmação, sem '
          'do/does/did: “tell me where the station is”, não “where is the '
          'station”. Confira “$excerpt”.',
    EnglishHintKind.missingSubject =>
      'Em inglês a frase precisa de sujeito: “It is raining”, não “Is '
          'raining”. Confira “$excerpt”.',
    EnglishHintKind.ageWithHave =>
      'Idade usa “be”: “I am 30 (years old)”, não “I have 30 years”. '
          'Confira “$excerpt”.',
  };
}

/// The hints for [english], in the order they appear; empty when nothing
/// looks wrong.
List<EnglishHint> englishHints(String english) {
  final hints = <EnglishHint>[];
  for (final clause in english.split(RegExp(r'[.!;\n]+|\?(?=\s|$)'))) {
    final text = clause.trim();
    if (text.isEmpty) continue;
    final inverted = _invertedIndirect(text);
    if (inverted != null) {
      hints.add(EnglishHint(EnglishHintKind.indirectQuestion, inverted));
    }
    final missing = _missingSubject.firstMatch(text);
    if (missing != null && !_isQuestion(english, text)) {
      hints.add(
        EnglishHint(EnglishHintKind.missingSubject, missing.group(0)!.trim()),
      );
    }
    final age = _ageWithHave.firstMatch(text);
    if (age != null) {
      hints.add(EnglishHint(EnglishHintKind.ageWithHave, age.group(0)!));
    }
  }
  return hints;
}

// ── Indirect questions ────────────────────────────────────────────────

/// Verbs (and phrases) that take a question as their object.
const _askers =
    r'explain|tell(?:\s+(?:me|us|him|her|them))?|know|knows|wonder|ask|'
    r'show(?:\s+(?:me|us))?|understand|remember|sure|idea|find\s+out|'
    r'figure\s+out|check|see|guess|imagine|decide|forgot|forget';

const _whWords = r'how|what|where|when|why|who|which';

const _auxiliaries =
    r'do|does|did|is|are|was|were|am|can|could|will|would|should|has|have';

/// Words that start a subject: after the auxiliary they show the question
/// kept its inverted order ("how does THIS endpoint work"). A word like
/// "happening" there means the wh-word is the subject ("what is
/// happening"), which is right.
const _subjectStarts =
    r'i|you|he|she|it|we|they|this|that|these|those|the|a|an|my|your|his|'
    r'her|our|their|its|there|someone|somebody|everyone|people';

/// A word, apostrophes included ("don't", "it’s").
const _word = r"[\w'’]+";

final _indirect = RegExp(
  r'\b(?:'
  '$_askers'
  r')\b'
  // Up to four words in between: "explain step by step how".
  r'(?:\s+'
  '$_word'
  r'){0,4}?\s+'
  r'((?:'
  '$_whWords'
  r')'
  r'(?:\s+(?:much|many|long|often|far|old|time|kind\s+of|one|way))?'
  r'\s+(?:'
  '$_auxiliaries'
  r')\s+(?:'
  '$_subjectStarts'
  r')\b'
  r'(?:\s+'
  '$_word'
  r'){0,3})',
  caseSensitive: false,
);

String? _invertedIndirect(String clause) =>
    _indirect.firstMatch(clause)?.group(1);

// ── Missing subject ───────────────────────────────────────────────────

/// A statement opening on "is/was" + a word that is not a subject:
/// Portuguese drops the "it" ("Está chovendo", "É importante").
final _missingSubject = RegExp(
  r'^(?:is|was)\s+(?!(?:there|it|this|that|he|she|the|a|an|my|your|his|'
  r'her|our|their|its|you|we|they|i)\b)'
  '$_word'
  r'(?:\s+'
  '$_word'
  r')?',
  caseSensitive: false,
);

/// The clause ended in a question mark in the full text: "Is ready?" is
/// still odd, but a question reads differently and is left alone.
bool _isQuestion(String full, String clause) {
  final at = full.indexOf(clause);
  if (at < 0) return false;
  final after = full.substring(at + clause.length).trimLeft();
  return after.startsWith('?');
}

// ── Age ───────────────────────────────────────────────────────────────

const _numberWords =
    r'one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|'
    r'thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|'
    r'twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety';

/// "I have 30 years" (but not "30 years of experience", "years ago", "years
/// old" or "years in the company").
final _ageWithHave = RegExp(
  r'\b\w+\s+(?:have|has|had)\s+(?:\d+|(?:'
  '$_numberWords'
  r')(?:[\s-](?:'
  '$_numberWords'
  r'))?)\s+years\b'
  r'(?!\s+(?:of|ago|old|in|at|on|with|to|since|working|experience|here|'
  r'there))',
  caseSensitive: false,
);
