import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The CMU Pronouncing Dictionary bundled with the app (built by
/// tool/build_pronunciation_asset.py): offline, ~126k American English
/// words.
abstract final class AssetPronunciationLexicon {
  static const asset = 'assets/pronunciation/cmudict.txt.gz';
  static const licenseAsset = 'assets/pronunciation/CMUDICT_LICENSE';

  /// Reads and parses the dictionary off the UI thread (about a second on
  /// a low-end phone; the cards must not stutter meanwhile).
  static Future<PronunciationLexicon> load() async {
    final data = await rootBundle.load(asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final entries = await Isolate.run(() => parse(bytes));
    return MapPronunciationLexicon(entries);
  }

  /// `word<TAB>PHONES` lines, gzipped.
  @visibleForTesting
  static Map<String, String> parse(Uint8List gzipped) {
    final text = utf8.decode(gzip.decode(gzipped));
    final entries = <String, String>{};
    for (final line in const LineSplitter().convert(text)) {
      final tab = line.indexOf('\t');
      if (tab > 0) entries[line.substring(0, tab)] = line.substring(tab + 1);
    }
    return entries;
  }

  /// Shows the dictionary's licence on the app's licences page, as it
  /// requires.
  static void registerLicense() {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const [
        'CMU Pronouncing Dictionary',
      ], await rootBundle.loadString(licenseAsset));
    });
  }
}
