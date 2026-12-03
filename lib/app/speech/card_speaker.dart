import 'dart:developer';

import 'package:flutter_tts/flutter_tts.dart';

/// Reads card phrases aloud.
abstract interface class CardSpeaker {
  Future<void> speak(String text);
  Future<void> stop();
}

/// Silent speaker, for tests and platforms without a TTS engine.
class NoopCardSpeaker implements CardSpeaker {
  const NoopCardSpeaker();

  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stop() async {}
}

/// Uses the device's text-to-speech engine (offline on most Android phones)
/// with an English voice, since card fronts are English phrases.
class DeviceCardSpeaker implements CardSpeaker {
  DeviceCardSpeaker({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  Future<void>? _setup;

  Future<void> _ensureSetup() => _setup ??= () async {
    await _tts.setLanguage('en-US');
    // A bit slower than the default: easier to follow while learning.
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(false);
  }();

  @override
  Future<void> speak(String text) async {
    final phrase = text.trim();
    if (phrase.isEmpty) return;
    try {
      await _ensureSetup();
      await _tts.stop();
      await _tts.speak(phrase);
    } catch (error) {
      // No engine / voice installed: the review must go on silently.
      log('FluentCards: text-to-speech failed', error: error);
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (error) {
      log('FluentCards: text-to-speech stop failed', error: error);
    }
  }
}
