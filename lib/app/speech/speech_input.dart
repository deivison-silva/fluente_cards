import 'dart:developer';

import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why a dictation could not start or produced nothing.
enum SpeechFailure {
  /// The microphone permission was denied.
  permissionDenied,

  /// No speech recognition service on the phone.
  unavailable,

  /// Nothing was understood (silence, noise).
  noMatch,

  /// The recognizer needs the network and there is none, and the offline
  /// pack for the language is not installed.
  network,

  /// Anything else.
  other,
}

/// The language the user speaks.
enum SpeechLanguage {
  /// Creating cards: the phrase the user wants to learn.
  portuguese('pt_BR'),

  /// Reviewing in "Fala": the user's answer in English.
  english('en_US');

  const SpeechLanguage(this.localeId);

  final String localeId;
}

/// Dictation through the phone's own recognizer.
abstract interface class SpeechInput {
  /// Starts listening. [onText] gets the words as they are recognized;
  /// [onDone] fires once when listening ends, with the failure if any.
  /// Returns `false` when listening could not start ([onDone] is called
  /// with the reason).
  Future<bool> listen({
    required void Function(String text) onText,
    required void Function(SpeechFailure? failure) onDone,
    SpeechLanguage language = SpeechLanguage.portuguese,
  });

  /// Stops listening; the last words recognized are kept.
  Future<void> stop();

  /// Opens this app's system page, where a denied microphone permission
  /// can be granted.
  Future<void> openPermissionSettings();
}

/// Speech input that never hears anything (tests, unsupported platforms).
class NoopSpeechInput implements SpeechInput {
  const NoopSpeechInput();

  @override
  Future<bool> listen({
    required void Function(String text) onText,
    required void Function(SpeechFailure? failure) onDone,
    SpeechLanguage language = SpeechLanguage.portuguese,
  }) async {
    onDone(SpeechFailure.unavailable);
    return false;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> openPermissionSettings() async {}
}

/// Uses Android's speech recognizer (`speech_to_text`). It only runs while
/// the user is dictating, so it costs nothing and barely touches the battery.
class DeviceSpeechInput implements SpeechInput {
  DeviceSpeechInput({SpeechToText? speech, MethodChannel? systemChannel})
    : _speech = speech ?? SpeechToText(),
      _system =
          systemChannel ??
          const MethodChannel('dev.deivisonsilva.fluent_cards/system');

  final SpeechToText _speech;
  final MethodChannel _system;

  /// The plugin takes its listeners once, at initialization; they forward
  /// to the dictation in progress.
  void Function(SpeechFailure? failure)? _onDone;
  SpeechFailure? _lastFailure;
  bool _heardSomething = false;

  @override
  Future<bool> listen({
    required void Function(String text) onText,
    required void Function(SpeechFailure? failure) onDone,
    SpeechLanguage language = SpeechLanguage.portuguese,
  }) async {
    try {
      final ready = await _speech.initialize(
        onError: _handleError,
        onStatus: _handleStatus,
      );
      if (!ready) {
        onDone(
          await _speech.hasPermission
              ? SpeechFailure.unavailable
              : SpeechFailure.permissionDenied,
        );
        return false;
      }

      _onDone = onDone;
      _lastFailure = null;
      _heardSomething = false;
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) {
          if (result.recognizedWords.isEmpty) return;
          _heardSomething = true;
          onText(result.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          localeId: language.localeId,
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
          autoPunctuation: true,
          pauseFor: const Duration(seconds: 3),
          listenFor: const Duration(seconds: 45),
        ),
      );
      return true;
    } catch (error) {
      log('FluentCards: speech recognition failed', error: error);
      _finish(SpeechFailure.other);
      onDone(SpeechFailure.other);
      return false;
    }
  }

  void _handleError(SpeechRecognitionError error) {
    log('FluentCards: speech error ${error.errorMsg}');
    _lastFailure = switch (error.errorMsg) {
      'error_permission' => SpeechFailure.permissionDenied,
      'error_no_match' || 'error_speech_timeout' => SpeechFailure.noMatch,
      'error_network' ||
      'error_network_timeout' ||
      'error_server' ||
      'error_server_disconnected' ||
      'error_language_unavailable' ||
      'error_language_not_supported' => SpeechFailure.network,
      _ => SpeechFailure.other,
    };
    if (error.permanent) _finish(_lastFailure);
  }

  void _handleStatus(String status) {
    if (status == SpeechToText.doneStatus) {
      _finish(_lastFailure ?? (_heardSomething ? null : SpeechFailure.noMatch));
    }
  }

  /// Reports the end of the dictation once.
  void _finish(SpeechFailure? failure) {
    final onDone = _onDone;
    _onDone = null;
    onDone?.call(failure);
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (error) {
      log('FluentCards: speech stop failed', error: error);
    }
  }

  @override
  Future<void> openPermissionSettings() async {
    try {
      await _system.invokeMethod<void>('openAppSettings');
    } on PlatformException catch (error) {
      log('FluentCards: openAppSettings failed', error: error);
    } on MissingPluginException catch (error) {
      log('FluentCards: openAppSettings unavailable', error: error);
    }
  }
}
