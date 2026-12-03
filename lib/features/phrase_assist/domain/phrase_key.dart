/// Comparison form of a phrase: lower case, no accents, no punctuation, and
/// hyphenated words joined ("e-mail" = "email"). Two phrases with the same
/// key read the same to a person.
///
/// Works for Portuguese and English (English has no accents to strip, and
/// apostrophes are dropped too: "I'm" = "im").
String phraseKey(String text) {
  final buffer = StringBuffer();
  var pendingSpace = false;
  for (final rune in text.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    if (char == '-' || char == "'" || char == '’') continue;
    final plain = _plain[char] ?? char;
    if (_isWordChar(plain)) {
      if (pendingSpace && buffer.isNotEmpty) buffer.write(' ');
      pendingSpace = false;
      buffer.write(plain);
    } else {
      pendingSpace = true;
    }
  }
  return buffer.toString();
}

/// True when [a] and [b] have the same [phraseKey].
bool samePhrase(String a, String b) => phraseKey(a) == phraseKey(b);

/// True when [phrase] appears in [text] as whole words, both given as keys.
bool keyContains(String text, String phrase) =>
    phrase.isNotEmpty && ' $text '.contains(' $phrase ');

bool _isWordChar(String char) {
  final unit = char.codeUnitAt(0);
  return (unit >= 0x61 && unit <= 0x7a) || (unit >= 0x30 && unit <= 0x39);
}

const _plain = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ç': 'c', 'ñ': 'n',
};
