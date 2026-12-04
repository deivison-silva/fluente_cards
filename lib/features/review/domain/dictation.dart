/// Compares what the user typed after hearing a phrase with the phrase
/// itself, word by word.
///
/// Only listening mistakes count: what sounds the same is the same (case,
/// punctuation, apostrophes, "I'm" = "I am", "2" = "two"), and a small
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

  /// Words that are not in the phrase were added.
  bool get hasExtras => words.any((w) => w.mark == DictationMark.extra);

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

/// Splits into comparable words. What sounds the same compares the same:
/// apostrophes are dropped ("it's" = "its"), long forms join into their
/// contraction ("I am" = "I'm" = "Im", "going to" = "gonna") and numbers
/// become words ("2" = "two"). Each word keeps how it was written.
List<_Word> _words(String text) {
  final raw = text.replaceAll('’', "'").replaceAll('-', ' ');
  final words = <_Word>[];
  for (final match in RegExp(r"[A-Za-z0-9']+").allMatches(raw)) {
    final shown = match.group(0)!.replaceAll(RegExp(r"^'+|'+$"), '');
    if (shown.isEmpty) continue;
    var key = shown.toLowerCase().replaceAll("'", '');
    final number = int.tryParse(key);
    if (number != null && number < _numbers.length) key = _numbers[number];
    words.add(_Word(shown, _single[key] ?? key));
  }

  final out = <_Word>[];
  for (var i = 0; i < words.length; i++) {
    final joined = i + 1 < words.length
        ? _pairs['${words[i].key} ${words[i + 1].key}']
        : null;
    if (joined != null) {
      out.add(_Word('${words[i].shown} ${words[i + 1].shown}', joined));
      i++;
    } else {
      out.add(words[i]);
    }
  }
  return out;
}

/// One-word spellings of the same sound.
const _single = {'cannot': 'cant'};

/// Two words said as one: the key of their contraction, without the
/// apostrophe.
final Map<String, String> _pairs = {
  for (final pronoun in ['i', 'you', 'we', 'they', 'he', 'she']) ...{
    '$pronoun will': '${pronoun}ll',
    '$pronoun would': '${pronoun}d',
    '$pronoun have': '${pronoun}ve',
  },
  'i am': 'im',
  'you are': 'youre',
  'we are': 'were',
  'they are': 'theyre',
  for (final word in [
    'he',
    'she',
    'it',
    'that',
    'what',
    'there',
    'here',
    'who',
    'where',
    'how',
  ])
    '$word is': '${word}s',
  for (final verb in [
    'do',
    'does',
    'did',
    'is',
    'was',
    'were',
    'are',
    'could',
    'would',
    'should',
    'have',
    'has',
    'had',
    'need',
    'must',
  ])
    '$verb not': '${verb}nt',
  'can not': 'cant',
  'will not': 'wont',
  'let us': 'lets',
  'going to': 'gonna',
  'want to': 'wanna',
  'got to': 'gotta',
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
