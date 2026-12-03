import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:flutter_test/flutter_test.dart';

const _lexicon = MapPronunciationLexicon({
  'i': 'AY1',
  'am': 'AE1 M',
  'tired': 'T AY1 ER0 D',
  'want': 'W AA1 N T',
  'to': 'T UW1',
  'go': 'G OW1',
  'eat': 'IY1 T',
  'where': 'W EH1 R',
  'are': 'AA1 R',
  'you': 'Y UW1',
  'from': 'F R AH1 M',
  'the': 'DH AH0',
  'apple': 'AE1 P AH0 L',
  'box': 'B AA1 K S',
  'user': 'Y UW1 Z ER0',
  "don't": 'D OW1 N T',
  'is': 'IH1 Z',
  'down': 'D AW1 N',
});

void main() {
  test('a phrase in both notations', () {
    final p = transcribe('I am tired', _lexicon);
    expect(p.ipa, 'aɪ æm ˈtaɪɚd');
    expect(p.reading, 'ái ém TÁI-ârd');
    expect(p.unknownWords, isEmpty);
  });

  test('short forms in the middle of a phrase, full ones at the end', () {
    expect(transcribe('I want to go', _lexicon).ipa, 'aɪ wɑːnt tə ɡoʊ');
    expect(transcribe('Where are you from?', _lexicon).ipa, 'wer ɚ juː frʌm');
    expect(transcribe('I want to.', _lexicon).ipa, 'aɪ wɑːnt tuː');
  });

  test('"the" and "to" before a vowel', () {
    expect(transcribe('the apple', _lexicon).ipa, 'ði ˈæpəl');
    expect(transcribe('the box', _lexicon).ipa, 'ðə bɑːks');
    expect(transcribe('want to eat', _lexicon).ipa, 'wɑːnt tu iːt');
  });

  test('unknown words stay as written and are listed', () {
    final p = transcribe('The Kubernetes box is down', _lexicon);
    expect(p.ipa, 'ðə Kubernetes bɑːks ɪz daʊn');
    expect(p.unknownWords, ['Kubernetes']);
    expect(p.isEmpty, isFalse);
    expect(transcribe('Kubernetes', _lexicon).isEmpty, isTrue);
  });

  test('possessives and curly apostrophes', () {
    expect(transcribe("user's", _lexicon).ipa, 'ˈjuːzɚz');
    expect(transcribe('box’s', _lexicon).ipa, 'ˈbɑːksɪz');
    expect(transcribe('I don’t', _lexicon).ipa, 'aɪ doʊnt');
  });

  group('PronunciationService', () {
    test('loads the dictionary once and caches phrases', () async {
      var loads = 0;
      final service = PronunciationService(() async {
        loads++;
        return _lexicon;
      });
      expect(service.cached('I am tired'), isNull);
      expect((await service.of('I am tired'))!.ipa, 'aɪ æm ˈtaɪɚd');
      await service.of('tired');
      expect(loads, 1);
      expect(service.cached(' I am tired ')!.reading, 'ái ém TÁI-ârd');
    });

    test('nothing when the dictionary is missing or fails', () async {
      expect(await PronunciationService.unavailable().of('I am'), isNull);
      final failing = PronunciationService(() async => throw Exception('x'));
      expect(await failing.of('I am'), isNull);
    });

    test('nothing when no word is known', () async {
      final service = PronunciationService(() async => _lexicon);
      expect(await service.of('Kubernetes'), isNull);
    });
  });
}
