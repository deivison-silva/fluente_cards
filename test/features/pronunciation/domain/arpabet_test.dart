import 'package:fluent_cards/features/pronunciation/domain/arpabet.dart';
import 'package:flutter_test/flutter_test.dart';

String ipa(String phones) => toIpa(parsePhones(phones));
String reading(String phones) => toBrazilianReading(parsePhones(phones));

void main() {
  test('syllables take the longest legal onset', () {
    final syllables = syllabify(parsePhones('EH1 K S T R AH0'));
    expect(syllables.map((s) => s.coda.map((p) => p.symbol).join()), ['K', '']);
    expect(syllables.last.onset.map((p) => p.symbol), ['S', 'T', 'R']);
  });

  group('IPA', () {
    test('marks the strong syllable only in longer words', () {
      expect(ipa('T AY1 ER0 D'), 'ˈtaɪɚd');
      expect(ipa('P R AH0 D AH1 K SH AH0 N'), 'prəˈdʌkʃən');
      expect(ipa('K R AE1 SH'), 'kræʃ');
    });

    test('long vowels look different from short ones', () {
      expect(ipa('SH IY1 P'), 'ʃiːp');
      expect(ipa('SH IH1 P'), 'ʃɪp');
    });

    test('secondary stress', () {
      expect(ipa('Y EH1 S T ER0 D EY2'), 'ˈjestɚˌdeɪ');
    });
  });

  group('Brazilian reading', () {
    test('strong syllable in capitals, split by hyphens', () {
      expect(reading('T AY1 ER0 D'), 'TÁI-ârd');
      expect(reading('P R AH0 D AH1 K SH AH0 N'), 'prâ-DÂK-chân');
    });

    test('ii and uu only for long stressed vowels', () {
      expect(reading('SH IY1 P'), 'chiip');
      expect(reading('F R AY1 D IY0'), 'FRÁI-di');
    });

    test('keeps Portuguese spelling from changing the sound', () {
      expect(reading('B EY1 S IH0 K'), 'BEI-ssik'); // not "bei-zik"
      expect(reading('G IH1 V'), 'guiv'); // not "jiv"
      expect(reading('HH AW1 S'), 'rráus');
    });
  });
}
