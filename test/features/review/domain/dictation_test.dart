import 'package:fluent_cards/features/review/domain/dictation.dart';
import 'package:flutter_test/flutter_test.dart';

List<DictationMark> marks(String expected, String typed) =>
    checkDictation(expected, typed).words.map((w) => w.mark).toList();

const c = DictationMark.correct;
const a = DictationMark.almost;
const w = DictationMark.wrong;
const m = DictationMark.missing;
const x = DictationMark.extra;

void main() {
  test('case and punctuation are not mistakes', () {
    final result = checkDictation(
      'Could you walk me through this?',
      'could you walk me through this',
    );
    expect(result.isPerfect, isTrue);
    expect(result.heard, 6);
    expect(result.total, 6);
  });

  test('contractions and digits count as the same', () {
    expect(
      checkDictation(
        "I'm going to call you at 2",
        'I am gonna call you at two',
      ).isPerfect,
      isTrue,
    );
    expect(
      checkDictation("It's done, isn't it?", 'it is done is not it').isPerfect,
      isTrue,
    );
    expect(checkDictation('We don’t know', "we don't know").isPerfect, isTrue);
  });

  test('contractions typed without the apostrophe', () {
    expect(
      checkDictation(
        "I'm looking forward to it",
        'Im looking forward to it',
      ).isPerfect,
      isTrue,
    );
    expect(
      checkDictation(
        "You're right, I don't know",
        'youre right i dont know',
      ).isPerfect,
      isTrue,
    );
    // Same sound, so not a listening mistake.
    expect(checkDictation("It's here", 'its here').isPerfect, isTrue);
    expect(marks('We were there', 'we were there'), [c, c, c]);
  });

  test('possessives sound like plurals', () {
    expect(marks("The user's data", "the user's data"), [c, c, c]);
    expect(marks("The user's data", 'the users data'), [c, c, c]);
  });

  test('small typos in long words are "almost"', () {
    expect(marks('Walk me through this', 'walk me trough this'), [c, c, a, c]);
    // Short words have no room for typos: "me" / "my" is a listening slip.
    expect(marks('Walk me through this', 'walk my through this'), [c, w, c, c]);
  });

  test('missing, wrong and extra words line up where they belong', () {
    final result = checkDictation(
      'I need to follow through',
      'I need follow thru today',
    );
    expect(result.words.map((w) => w.mark), [c, c, m, c, w, x]);
    expect(result.words[4].expected, 'through');
    expect(result.words[4].typed, 'thru');
    expect(result.words[5].typed, 'today');
    expect(result.heard, 3);
    expect(result.total, 5);
    expect(result.isPerfect, isFalse);
  });

  test('nothing typed: every word missing', () {
    final result = checkDictation('Thanks a lot', '');
    expect(result.words.map((w) => w.mark), [m, m, m]);
    expect(result.heard, 0);
  });

  test('words show as written in the phrase', () {
    final words = checkDictation("I'm here", '').words;
    expect(words.map((w) => w.expected), ["I'm", 'here']);
    expect(checkDictation('I am here', '').words.first.expected, 'I am');
  });
}
