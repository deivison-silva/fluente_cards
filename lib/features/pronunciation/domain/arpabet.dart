/// Turns ARPAbet phones (the CMU Pronouncing Dictionary's notation, e.g.
/// `T AY1 ER0 D`) into IPA and into an approximate reading for Brazilians.
library;

/// One phone of a word: [symbol] without the stress digit, and the stress
/// (0 none, 1 primary, 2 secondary) when it is a vowel.
class Phone {
  const Phone(this.symbol, [this.stress]);

  /// Parses `AY1`, `T`, … .
  factory Phone.parse(String token) {
    final last = token.codeUnitAt(token.length - 1);
    if (last >= 0x30 && last <= 0x39) {
      return Phone(token.substring(0, token.length - 1), last - 0x30);
    }
    return Phone(token);
  }

  final String symbol;
  final int? stress;

  bool get isVowel => stress != null || _vowels.contains(symbol);

  static const _vowels = {
    'AA', 'AE', 'AH', 'AO', 'AW', 'AY', 'EH', 'ER', //
    'EY', 'IH', 'IY', 'OW', 'OY', 'UH', 'UW',
  };
}

/// Parses `T AY1 ER0 D`.
List<Phone> parsePhones(String phones) => [
  for (final token in phones.trim().split(RegExp(r'\s+')))
    if (token.isNotEmpty) Phone.parse(token),
];

/// A syllable: the consonants before the vowel, the vowel, and the
/// consonants after it.
class Syllable {
  const Syllable(this.onset, this.nucleus, this.coda);

  final List<Phone> onset;
  final Phone nucleus;
  final List<Phone> coda;

  int get stress => nucleus.stress ?? 0;
}

/// Consonant clusters English allows at the start of a syllable; the
/// consonants between two vowels go to the second one as far as they form
/// one of these ("ex-tra", not "ext-ra").
const _onsets = {
  'P R', 'T R', 'K R', 'B R', 'D R', 'G R', 'F R', 'TH R', 'SH R', //
  'P L', 'K L', 'B L', 'G L', 'F L', 'S L',
  'S P', 'S T', 'S K', 'S M', 'S N', 'S W', 'S F',
  'T W', 'K W', 'D W', 'G W', 'TH W',
  'P Y', 'B Y', 'K Y', 'F Y', 'M Y', 'V Y', 'HH Y',
  'S P R', 'S T R', 'S K R', 'S P L', 'S K W', 'S P Y', 'S K Y',
};

bool _isOnset(List<Phone> consonants) {
  if (consonants.isEmpty) return true;
  if (consonants.length == 1) return consonants.single.symbol != 'NG';
  return _onsets.contains(consonants.map((p) => p.symbol).join(' '));
}

/// Splits a word's phones into syllables (maximal onset). A word with no
/// vowel (rare abbreviations) gives an empty list.
List<Syllable> syllabify(List<Phone> phones) {
  final vowelAt = [
    for (var i = 0; i < phones.length; i++)
      if (phones[i].isVowel) i,
  ];
  if (vowelAt.isEmpty) return const [];

  final syllables = <Syllable>[];
  var onsetStart = 0;
  for (var v = 0; v < vowelAt.length; v++) {
    final here = vowelAt[v];
    final onset = phones.sublist(onsetStart, here);
    List<Phone> coda;
    if (v == vowelAt.length - 1) {
      coda = phones.sublist(here + 1);
    } else {
      final between = phones.sublist(here + 1, vowelAt[v + 1]);
      var split = 0;
      while (!_isOnset(between.sublist(split))) {
        split++;
      }
      coda = between.sublist(0, split);
      onsetStart = here + 1 + split;
    }
    syllables.add(Syllable(onset, phones[here], coda));
  }
  return syllables;
}

// ── IPA ─────────────────────────────────────────────────────────────────

/// American IPA as learner dictionaries print it (Cambridge style): long
/// vowels marked, so "ship" /ʃɪp/ and "sheep" /ʃiːp/ look different.
String toIpa(List<Phone> phones) {
  final syllables = syllabify(phones);
  if (syllables.isEmpty) return phones.map(_ipaConsonant).join();
  final marked = syllables.length > 1;
  final out = StringBuffer();
  for (final s in syllables) {
    if (marked && s.stress == 1) out.write('ˈ');
    if (marked && s.stress == 2) out.write('ˌ');
    s.onset.map(_ipaConsonant).forEach(out.write);
    out.write(_ipaVowel(s.nucleus));
    s.coda.map(_ipaConsonant).forEach(out.write);
  }
  return out.toString();
}

String _ipaVowel(Phone p) {
  final stressed = (p.stress ?? 0) > 0;
  return switch (p.symbol) {
    'AA' => 'ɑː',
    'AE' => 'æ',
    'AH' => stressed ? 'ʌ' : 'ə',
    'AO' => 'ɔː',
    'AW' => 'aʊ',
    'AY' => 'aɪ',
    'EH' => 'e',
    'ER' => stressed ? 'ɝː' : 'ɚ',
    'EY' => 'eɪ',
    'IH' => 'ɪ',
    'IY' => stressed ? 'iː' : 'i',
    'OW' => 'oʊ',
    'OY' => 'ɔɪ',
    'UH' => 'ʊ',
    'UW' => stressed ? 'uː' : 'u',
    _ => p.symbol.toLowerCase(),
  };
}

String _ipaConsonant(Phone p) => switch (p.symbol) {
  'CH' => 'tʃ',
  // The American "t" between vowels ("water"): a quick tap.
  'DX' => 'ɾ',
  'DH' => 'ð',
  'G' => 'ɡ',
  'HH' => 'h',
  'JH' => 'dʒ',
  'NG' => 'ŋ',
  'R' => 'r',
  'SH' => 'ʃ',
  'TH' => 'θ',
  'Y' => 'j',
  'ZH' => 'ʒ',
  _ when p.isVowel => _ipaVowel(p),
  _ => p.symbol.toLowerCase(),
};

// ── Brazilian reading ───────────────────────────────────────────────────

/// How a Brazilian would write the sound, syllables split by "-" and the
/// strong one in capitals: "tired" → "TÁI-ârd". Approximate on purpose;
/// the IPA is the precise one.
String toBrazilianReading(List<Phone> phones) {
  final syllables = syllabify(phones);
  if (syllables.isEmpty) return phones.map(_ptConsonant).join();
  final marked = syllables.length > 1;
  final parts = <String>[];
  for (var i = 0; i < syllables.length; i++) {
    final s = syllables[i];
    final vowel = _ptVowel(s.nucleus);
    final out = StringBuffer();
    for (var c = 0; c < s.onset.length; c++) {
      final phone = s.onset[c];
      final last = c == s.onset.length - 1;
      // Between vowels a single "s" reads as "z" in Portuguese.
      if (phone.symbol == 'S' &&
          s.onset.length == 1 &&
          i > 0 &&
          syllables[i - 1].coda.isEmpty) {
        out.write('ss');
      } else if (phone.symbol == 'G' && last && _frontVowel(vowel)) {
        out.write('gu'); // "gi" would read "ji"
      } else {
        out.write(_ptConsonant(phone));
      }
    }
    out.write(vowel);
    s.coda.map(_ptConsonant).forEach(out.write);
    final text = out.toString();
    parts.add(marked && s.stress == 1 ? text.toUpperCase() : text);
  }
  return parts.join('-');
}

bool _frontVowel(String vowel) => 'eéêiíy'.contains(vowel[0]);

String _ptVowel(Phone p) => switch (p.symbol) {
  'AA' => 'á',
  'AE' => 'é',
  'AH' => 'â',
  'AO' => 'ó',
  'AW' => 'áu',
  'AY' => 'ái',
  'EH' => 'é',
  'ER' => 'âr',
  'EY' => 'ei',
  'IH' => 'i',
  'IY' => (p.stress ?? 0) > 0 ? 'ii' : 'i',
  'OW' => 'ôu',
  'OY' => 'ói',
  'UH' => 'u',
  'UW' => (p.stress ?? 0) > 0 ? 'uu' : 'u',
  _ => p.symbol.toLowerCase(),
};

String _ptConsonant(Phone p) => switch (p.symbol) {
  'CH' => 'tch',
  // Same tap as the "r" in "caro".
  'DX' => 'r',
  'DH' => 'dh',
  'HH' => 'rr',
  'JH' => 'dj',
  'NG' => 'ng',
  'SH' => 'ch',
  'TH' => 'th',
  'ZH' => 'j',
  _ when p.isVowel => _ptVowel(p),
  _ => p.symbol.toLowerCase(),
};
