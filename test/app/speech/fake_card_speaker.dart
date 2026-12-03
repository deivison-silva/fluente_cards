import 'package:fluent_cards/app/speech/card_speaker.dart';

/// Speaker whose voice status the test sets; records what was asked of it.
class FakeCardSpeaker implements CardSpeaker {
  FakeCardSpeaker(this.status);

  VoiceStatus status;
  final List<String> spoken = [];

  /// The rate asked for each phrase in [spoken] (`null`: the default).
  final List<double?> rates = [];
  final List<VoiceStatus> setupOpened = [];
  bool canOpenSetup = true;

  @override
  Future<VoiceStatus> checkVoice({bool refresh = false}) async => status;

  @override
  Future<bool> speak(String text, {double? rate}) async {
    if (status != VoiceStatus.ready) return false;
    spoken.add(text);
    rates.add(rate);
    return true;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<bool> openVoiceSetup(VoiceStatus status) async {
    setupOpened.add(status);
    return canOpenSetup;
  }
}
