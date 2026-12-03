import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:flutter_test/flutter_test.dart';

const _lexicon = MapPronunciationLexicon({
  'i': 'AY1',
  "i'm": 'AY1 M',
  'going': 'G OW1 IH0 NG',
  'to': 'T UW1',
  'call': 'K AO1 L',
  'the': 'DH AH0',
  'store': 'S T AO1 R',
  'want': 'W AA1 N T',
  'get': 'G EH1 T',
  'it': 'IH1 T',
  'done': 'D AH1 N',
  'water': 'W AO1 T ER0',
  'attack': 'AH0 T AE1 K',
  'not': 'N AA1 T',
  'at': 'AE1 T',
  'all': 'AO1 L',
  'let': 'L EH1 T',
  'me': 'M IY1',
  'know': 'N OW1',
  'kubernetes': 'K UW2 B ER0 N EH1 T IY0 Z',
});

List<String> tips(String phrase) =>
    transcribe(phrase, _lexicon).tips.map((t) => '$t').toList();

void main() {
  test('everyday reductions', () {
    expect(tips("I'm going to call"), ['going to → gonna']);
    expect(tips('I want to call'), ['want to → wanna']);
    expect(tips('Let me know'), ['Let me → lemme']);
  });

  test('"going to" a place is not "gonna"', () {
    expect(tips("I'm going to the store"), isEmpty);
    expect(tips("I'm going to."), isEmpty);
  });

  test('a pause breaks a reduction', () {
    expect(tips('I want, to call'), isEmpty);
  });

  test('the American t between vowels', () {
    expect(tips('water'), ['water → WÓ-râr']);
    // Stressed vowel after it: no tap.
    expect(tips('attack'), isEmpty);
  });

  test('across words, chained into one breath', () {
    expect(tips('get it done'), ['get it → gué-rit']);
    expect(tips('not at all'), ['not at all → ná-râ-ról']);
    expect(tips('get. it'), isEmpty);
  });

  test('a reduction is not explained twice', () {
    expect(tips('I want to get it'), ['want to → wanna', 'get it → gué-rit']);
  });

  test('the main IPA line stays as the dictionary has it', () {
    expect(transcribe('water', _lexicon).ipa, 'ˈwɔːtɚ');
  });
}
