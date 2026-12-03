import 'package:fluent_cards/features/pronunciation/domain/arpabet.dart';

/// How part of a phrase sounds when said at natural speed, which is what
/// makes real English feel too fast: "want to" → "wanna", and the American
/// t between vowels ("water" → "UÓ-rer").
class SpeechTip {
  const SpeechTip(this.written, this.sounds);

  /// As written in the phrase: "want to", "water".
  final String written;

  /// How it sounds: "wanna", "UÓ-rer".
  final String sounds;

  @override
  bool operator ==(Object other) =>
      other is SpeechTip && other.written == written && other.sounds == sounds;

  @override
  int get hashCode => Object.hash(written, sounds);

  @override
  String toString() => '$written → $sounds';
}

/// A word of the phrase, as [findConnectedSpeech] needs it.
class SpokenWord {
  const SpokenWord(this.written, this.phones, {required this.endsPhrase});

  final String written;

  /// `null` when the dictionary does not know the word.
  final List<Phone>? phones;

  /// A pause follows (end of phrase, or . , ? !).
  final bool endsPhrase;

  String get key => written.toLowerCase();
}

/// Reductions said in everyday speech. [needsVerb]: only when a verb
/// follows, since "going to the store" is not "gonna the store".
class _Reduction {
  const _Reduction(this.words, this.sounds, {this.needsVerb = false});

  final List<String> words;
  final String sounds;
  final bool needsVerb;
}

const _reductions = [
  _Reduction(['going', 'to'], 'gonna', needsVerb: true),
  _Reduction(['want', 'to'], 'wanna'),
  _Reduction(['got', 'to'], 'gotta', needsVerb: true),
  _Reduction(['have', 'to'], 'hafta', needsVerb: true),
  _Reduction(['has', 'to'], 'hasta', needsVerb: true),
  _Reduction(['kind', 'of'], 'kinda'),
  _Reduction(['sort', 'of'], 'sorta'),
  _Reduction(['lot', 'of'], 'lotta'),
  _Reduction(['out', 'of'], 'outta'),
  _Reduction(['give', 'me'], 'gimme'),
  _Reduction(['let', 'me'], 'lemme'),
  _Reduction(['what', 'are', 'you'], 'whatcha'),
  _Reduction(['what', 'do', 'you'], 'whaddaya'),
  _Reduction(['did', 'you'], 'didja'),
  _Reduction(['would', 'you'], 'wouldja'),
  _Reduction(['could', 'you'], 'couldja'),
  _Reduction(['should', 'you'], 'shouldja'),
  _Reduction(["don't", 'you'], 'doncha'),
  _Reduction(['got', 'you'], 'gotcha'),
  _Reduction(['bet', 'you'], 'betcha'),
  _Reduction(["don't", 'know'], 'dunno'),
];

/// Words after "going to", "got to"… that show it is not a verb.
const _notVerbs = {
  'the', 'a', 'an', 'my', 'your', 'his', 'her', 'its', 'our', 'their', //
  'this', 'that', 'these', 'those', 'me', 'him', 'us', 'them', 'it',
  'school', 'work', 'bed', 'church', 'town', 'class', 'sleep',
};

/// At most this many tips per phrase: a hint, not a lecture.
const _maxTips = 5;

List<SpeechTip> findConnectedSpeech(List<SpokenWord> words) {
  final tips = <SpeechTip>[];
  // Words already explained by a reduction get no t tip on top.
  final covered = <int>{};

  for (var i = 0; i < words.length; i++) {
    for (final r in _reductions) {
      if (!_matches(words, i, r)) continue;
      tips.add(
        SpeechTip(
          words.sublist(i, i + r.words.length).map((w) => w.written).join(' '),
          r.sounds,
        ),
      );
      covered.addAll([for (var k = i; k < i + r.words.length; k++) k]);
      break;
    }
  }

  var i = 0;
  while (i < words.length) {
    final phones = words[i].phones;
    if (phones == null || covered.contains(i)) {
      i++;
      continue;
    }

    // Across words, chained into one breath: "get it", "put it on",
    // "not at all".
    var last = i;
    while (_linksToNext(words, last, covered)) {
      last++;
    }
    if (last > i) {
      final joined = <Phone>[
        for (var k = i; k <= last; k++)
          ...() {
            final own = _flapInside(words[k].phones!) ?? words[k].phones!;
            return k < last
                ? [...own.sublist(0, own.length - 1), const Phone('DX')]
                : own;
          }(),
      ];
      tips.add(
        SpeechTip(
          words.sublist(i, last + 1).map((w) => w.written).join(' '),
          // Every word carries stress; in one breath none is louder.
          toBrazilianReading(joined).toLowerCase(),
        ),
      );
      i = last + 1;
      continue;
    }

    // Inside the word: "water", "better", "city".
    final inside = _flapInside(phones);
    if (inside != null) {
      tips.add(SpeechTip(words[i].written, toBrazilianReading(inside)));
    }
    i++;
  }

  return tips.toSet().take(_maxTips).toList();
}

bool _matches(List<SpokenWord> words, int at, _Reduction r) {
  if (at + r.words.length > words.length) return false;
  for (var k = 0; k < r.words.length; k++) {
    if (words[at + k].key != r.words[k]) return false;
    // A pause inside breaks it ("I want, to be honest…").
    if (k < r.words.length - 1 && words[at + k].endsPhrase) return false;
  }
  if (!r.needsVerb) return true;
  final last = at + r.words.length - 1;
  if (words[last].endsPhrase || last + 1 >= words.length) return false;
  return !_notVerbs.contains(words[last + 1].key);
}

/// The word with its t-between-vowels turned into a flap, or `null`.
/// American English flaps a t after a vowel (or r) and before an unstressed
/// vowel: "water", "better", "party", but not "attack" (stressed after).
List<Phone>? _flapInside(List<Phone> phones) {
  List<Phone>? out;
  for (var k = 1; k < phones.length - 1; k++) {
    final before = phones[k - 1], after = phones[k + 1];
    if (phones[k].symbol == 'T' &&
        (before.isVowel || before.symbol == 'R') &&
        after.isVowel &&
        (after.stress ?? 0) != 1) {
      (out ??= [...phones])[k] = const Phone('DX');
    }
  }
  return out;
}

/// Word [i] ends in a t that flaps into word [i] + 1 ("get it").
bool _linksToNext(List<SpokenWord> words, int i, Set<int> covered) {
  if (i + 1 >= words.length || words[i].endsPhrase) return false;
  if (covered.contains(i) || covered.contains(i + 1)) return false;
  final here = words[i].phones, next = words[i + 1].phones;
  return here != null &&
      next != null &&
      _endsInFlappableT(here) &&
      next.first.isVowel;
}

bool _endsInFlappableT(List<Phone> phones) =>
    phones.length >= 2 &&
    phones.last.symbol == 'T' &&
    (phones[phones.length - 2].isVowel ||
        phones[phones.length - 2].symbol == 'R');
