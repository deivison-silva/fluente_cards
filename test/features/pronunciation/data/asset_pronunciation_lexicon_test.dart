import 'dart:io';

import 'package:fluent_cards/features/pronunciation/data/asset_pronunciation_lexicon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the bundled dictionary parses and knows everyday words', () {
    final entries = AssetPronunciationLexicon.parse(
      File(AssetPronunciationLexicon.asset).readAsBytesSync(),
    );
    expect(entries.length, greaterThan(100000));
    expect(entries['tired'], 'T AY1 ER0 D');
    expect(entries["don't"], 'D OW1 N T');
    // First (most common) pronunciation only.
    expect(entries['the'], 'DH AH0');
  });

  test('the licence ships with it', () {
    expect(
      File(AssetPronunciationLexicon.licenseAsset).readAsStringSync(),
      contains('Carnegie Mellon University'),
    );
  });
}
