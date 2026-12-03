/// Compares what the user typed after hearing a phrase with the phrase
/// itself, word by word.
///
/// Only listening mistakes count: case, punctuation, contractions
/// ("I'm" = "I am") and digits ("2" = "two") are not mistakes, and a small
/// typo in a long word is "almost".
library;

enum DictationMark {
  /// Heard right.
  correct,

  /// Right word, small typo ("trough" for "through").
  almost,

  /// Another word was typed in its place ([DictationWord.typed]).
  wrong,

  /// Not typed at all.
  missing,

  /// Typed, but not in the phrase.
  extra,
}

class DictationWord {
  const DictationWord(this.mark, {this.expected, this.typed});

  final DictationMark mark;

  /// The phrase's word (`null` for [DictationMark.extra]).
  final String? expected;

  /// What was typed for it (`null` for [DictationMark.missing]).
  final String? typed;
}

class DictationResult {
  const DictationResult(this.words);

  /// In phrase order, extras where they were typed.
  final List<DictationWord> words;

  /// Words of the phrase.
  int get total => words.where((w) => w.mark != DictationMark.extra).length;

  /// Heard right, counting small typos.
  int get heard => words
      .where(
        (w) =>
            w.mark == DictationMark.correct || w.mark == DictationMark.almost,
      )
      .length;

  bool get isPerfect =>
      words.every((w) => w.mark == DictationMark.correct) && total > 0;
}

/// Checks [typed] against [expected].
DictationResult checkDictation(String expected, String typed) {
  final want = _words(expected);
  final got = _words(typed);

  // Edit-distance alignment of the two word lists; a typo-level difference
  // costs less than a wrong word, so "trough" pairs with "through".
  final n = want.length, m = got.length;
  final cost = List.generate(n + 1, (_) => List.filled(m + 1, 0));
  for (var i = 1; i <= n; i++) {
    cost[i][0] = i * _gap;
  }
  for (var j = 1; j <= m; j++) {
    cost[0][j] = j * _gap;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      cost[i][j] = [
        cost[i - 1][j - 1] + _pairCost(want[i - 1], got[j - 1]),
        cost[i - 1][j] + _gap, // missing
        cost[i][j - 1] + _gap, // extra
      ].reduce((a, b) => a < b ? a : b);
    }
  }

  final out = <DictationWord>[];
  var i = n, j = m;
  while (i > 0 || j > 0) {
    if (i > 0 &&
        j > 0 &&
        cost[i][j] == cost[i - 1][j - 1] + _pairCost(want[i - 1], got[j - 1])) {
      final w = want[i - 1], g = got[j - 1];
      out.add(
        DictationWord(
          _markFor(w.key, g.key),
          expected: w.shown,
          typed: g.shown,
        ),
      );
      i--;
      j--;
    } else if (i > 0 && cost[i][j] == cost[i - 1][j] + _gap) {
      out.add(
        DictationWord(DictationMark.missing, expected: want[i - 1].shown),
      );
      i--;
    } else {
      out.add(DictationWord(DictationMark.extra, typed: got[j - 1].shown));
      j--;
    }
  }
  return DictationResult(out.reversed.toList());
}

/// 0 same word, 2 typo, 5 or 6 a different word (5 when it looks alike):
/// cheaper than a missing plus an extra word (4 + 4), so a wrong word lines
/// up with the one it replaced, and with the closest one when in doubt
/// ("through" pairs with "thru", not "today").
int _pairCost(_Word a, _Word b) => switch (_markFor(a.key, b.key)) {
  DictationMark.correct => 0,
  DictationMark.almost => 2,
  _ => _distance(a.key, b.key) * 2 <= a.key.length ? 5 : 6,
};

/// A missing or an extra word.
const _gap = 4;

DictationMark _markFor(String want, String got) {
  if (want == got) return DictationMark.correct;
  if (want.length >= 4 && _distance(want, got) <= (want.length >= 8 ? 2 : 1)) {
    return DictationMark.almost;
  }
  return DictationMark.wrong;
}

/// A word as shown to the user, and the key it is compared by.
class _Word {
  const _Word(this.shown, this.key);

  final String shown;
  final String key;
}

/// Splits into comparable words: contractions and numbers expanded, so
/// "I'm 2" gives i, am, two (each shown as it was written).
List<_Word> _words(String text) {
  final out = <_Word>[];
  final raw = text.replaceAll('’', "'").replaceAll('-', ' ');
  for (final match in RegExp(r"[A-Za-z0-9']+").allMatches(raw)) {
    final shown = match.group(0)!.replaceAll(RegExp(r"^'+|'+$"), '');
    if (shown.isEmpty) continue;
    final keys = _expand(shown.toLowerCase());
    for (final key in keys) {
      out.add(_Word(keys.length == 1 ? shown : (key == 'i' ? 'I' : key), key));
    }
  }
  return out;
}

List<String> _expand(String word) {
  final whole = _contractions[word];
  if (whole != null) return whole.split(' ');
  final number = int.tryParse(word);
  if (number != null && number < _numbers.length) return [_numbers[number]];
  for (final MapEntry(key: suffix, value: full) in _suffixes.entries) {
    if (word.endsWith(suffix) && word.length > suffix.length) {
      return [word.substring(0, word.length - suffix.length), full];
    }
  }
  return [word];
}

/// Irregular ones; the regular ones come from [_suffixes].
const _contractions = {
  "can't": 'can not',
  'cannot': 'can not',
  "won't": 'will not',
  "shan't": 'shall not',
  "ain't": 'is not',
  "let's": 'let us',
  "y'all": 'you all',
  'gonna': 'going to',
  'wanna': 'want to',
  'gotta': 'got to',
  // "'s" only after these: elsewhere it is a possessive ("user's").
  "it's": 'it is',
  "that's": 'that is',
  "what's": 'what is',
  "there's": 'there is',
  "here's": 'here is',
  "he's": 'he is',
  "she's": 'she is',
  "who's": 'who is',
  "where's": 'where is',
  "how's": 'how is',
};

const _suffixes = {
  "n't": 'not',
  "'re": 'are',
  "'ve": 'have',
  "'ll": 'will',
  "'m": 'am',
  "'d": 'would',
};

const _numbers = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
  'sixteen', 'seventeen', 'eighteen', 'nineteen', 'twenty',
];

/// Levenshtein distance.
int _distance(String a, String b) {
  var previous = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      current[j] = [
        previous[j] + 1,
        current[j - 1] + 1,
        previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      ].reduce((x, y) => x < y ? x : y);
    }
    previous = current;
  }
  return previous[b.length];
}
