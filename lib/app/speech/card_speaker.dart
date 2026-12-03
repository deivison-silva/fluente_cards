import 'dart:async';
import 'dart:developer';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Whether the phone can read English phrases aloud.
enum VoiceStatus {
  /// An English voice is installed and usable offline.
  ready,

  /// A speech engine exists but its English voice data is missing.
  needsDownload,

  /// No text-to-speech engine at all on the device.
  noEngine,

  /// The check failed or timed out; the settings screen is the way out.
  unknown,
}

/// Reads card phrases aloud.
abstract interface class CardSpeaker {
  /// Checks (once, then cached) whether an English voice is usable. Pass
  /// [refresh] after the user may have changed something in the settings.
  Future<VoiceStatus> checkVoice({bool refresh = false});

  /// Reads [text] aloud, at [rate] when given (0.5 is the engine's normal
  /// speed; see `VoicePace`). Returns `false` when there is no usable
  /// voice, so the caller can guide the user instead of staying silent.
  Future<bool> speak(String text, {double? rate});

  Future<void> stop();

  /// Opens the system screen that fixes [status]: voice download, the Play
  /// Store page of a speech engine, or the text-to-speech settings. Returns
  /// `false` when no screen could be opened.
  Future<bool> openVoiceSetup(VoiceStatus status);
}

/// Silent speaker, for tests and platforms without a TTS engine.
class NoopCardSpeaker implements CardSpeaker {
  const NoopCardSpeaker();

  @override
  Future<VoiceStatus> checkVoice({bool refresh = false}) async =>
      VoiceStatus.ready;

  @override
  Future<bool> speak(String text, {double? rate}) async => true;

  @override
  Future<void> stop() async {}

  @override
  Future<bool> openVoiceSetup(VoiceStatus status) async => true;
}

/// Uses the device's text-to-speech engine (offline on most Android phones)
/// with an English voice, since card fronts are English phrases.
class DeviceCardSpeaker implements CardSpeaker {
  DeviceCardSpeaker({FlutterTts? tts, MethodChannel? systemChannel})
    : _tts = tts ?? FlutterTts(),
      _system =
          systemChannel ??
          const MethodChannel('dev.deivisonsilva.fluent_cards/system');

  final FlutterTts _tts;
  final MethodChannel _system;
  Future<VoiceStatus>? _status;
  Future<void>? _setup;

  /// A bit slower than the engine's default: easier to follow while
  /// learning. Used when [speak] gets no rate.
  static const _defaultRate = 0.45;
  double? _rate;

  /// Some engines (or a missing one) never answer; don't hang the UI.
  static const _timeout = Duration(seconds: 5);

  /// Android's `TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED`.
  static const _notInstalled = 'notInstalled';

  @override
  Future<VoiceStatus> checkVoice({bool refresh = false}) {
    if (refresh) _status = null;
    return _status ??= _detect();
  }

  Future<VoiceStatus> _detect() async {
    try {
      final engines = await _tts.getEngines.timeout(_timeout);
      if (engines is List && engines.isEmpty) return VoiceStatus.noEngine;

      final voice = await _bestEnglishVoice();
      if (voice != null) {
        await _tts.setVoice(voice).timeout(_timeout);
        await _configure();
        return VoiceStatus.ready;
      }

      // Engines that don't list their voices still answer this one.
      // `false` covers both "voice data missing" and "not supported": in
      // both cases installing voice data is the fix.
      final available = await _tts
          .isLanguageAvailable('en-US')
          .timeout(_timeout);
      if (available == true) {
        await _tts.setLanguage('en-US').timeout(_timeout);
        await _configure();
        return VoiceStatus.ready;
      }
      return VoiceStatus.needsDownload;
    } catch (error) {
      log('FluentCards: voice check failed', error: error);
      return VoiceStatus.unknown;
    }
  }

  /// An installed, offline English voice; en-US first, then any en-*.
  Future<Map<String, String>?> _bestEnglishVoice() async {
    final voices = await _tts.getVoices.timeout(_timeout);
    if (voices is! List) return null;

    Map<String, String>? fallback;
    for (final raw in voices) {
      if (raw is! Map) continue;
      final name = raw['name']?.toString();
      final locale = raw['locale']?.toString() ?? '';
      if (name == null || !locale.toLowerCase().startsWith('en')) continue;
      if (raw['network_required']?.toString() == '1') continue;
      final features = raw['features']?.toString() ?? '';
      if (features.split('\t').contains(_notInstalled)) continue;

      final voice = {'name': name, 'locale': locale};
      if (locale.toLowerCase().replaceAll('_', '-') == 'en-us') return voice;
      fallback ??= voice;
    }
    return fallback;
  }

  Future<void> _configure() => _setup ??= () async {
    await _setRate(_defaultRate);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(false);
  }();

  Future<void> _setRate(double rate) async {
    if (rate == _rate) return;
    await _tts.setSpeechRate(rate);
    _rate = rate;
  }

  @override
  Future<bool> speak(String text, {double? rate}) async {
    final phrase = text.trim();
    if (phrase.isEmpty) return true;
    if (await checkVoice() != VoiceStatus.ready) return false;
    try {
      await _tts.stop();
      await _setRate(rate ?? _defaultRate);
      final result = await _tts.speak(phrase);
      return result == 1;
    } catch (error) {
      log('FluentCards: text-to-speech failed', error: error);
      return false;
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

  @override
  Future<bool> openVoiceSetup(VoiceStatus status) async {
    switch (status) {
      case VoiceStatus.noEngine:
        if (await _open('openTtsStore')) return true;
      case VoiceStatus.needsDownload:
        String? engine;
        try {
          engine = (await _tts.getDefaultEngine.timeout(_timeout))?.toString();
        } catch (_) {}
        if (await _open('installVoiceData', {'engine': engine})) return true;
      case VoiceStatus.ready:
      case VoiceStatus.unknown:
        break;
    }
    return _open('openTtsSettings');
  }

  Future<bool> _open(String method, [Map<String, Object?>? arguments]) async {
    try {
      await _system.invokeMethod<void>(method, arguments);
      return true;
    } on PlatformException catch (error) {
      log('FluentCards: $method failed', error: error);
    } on MissingPluginException catch (error) {
      log('FluentCards: $method unavailable', error: error);
    }
    return false;
  }
}
