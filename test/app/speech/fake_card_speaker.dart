import 'package:fluent_cards/app/speech/card_speaker.dart';

/// Speaker whose voice status the test sets; records what was asked of it.
class FakeCardSpeaker implements CardSpeaker {
  FakeCardSpeaker(this.status);

  VoiceStatus status;
  final List<String> spoken = [];
  final List<VoiceStatus> setupOpened = [];
  bool canOpenSetup = true;

  @override
  Future<VoiceStatus> checkVoice({bool refresh = false}) async => status;

  @override
  Future<bool> speak(String text) async {
    if (status != VoiceStatus.ready) return false;
    spoken.add(text);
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
