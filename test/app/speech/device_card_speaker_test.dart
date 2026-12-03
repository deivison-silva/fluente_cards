import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ttsChannel = MethodChannel('flutter_tts');
  const systemChannel = MethodChannel('dev.deivisonsilva.fluent_cards/system');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<String> engines;
  late List<Map<String, String>> voices;
  late bool englishAvailable;
  late List<MethodCall> ttsCalls;
  late List<MethodCall> systemCalls;
  late Set<String> failingSystemMethods;

  setUp(() {
    engines = ['com.google.android.tts'];
    voices = [];
    englishAvailable = false;
    ttsCalls = [];
    systemCalls = [];
    failingSystemMethods = {};
    messenger.setMockMethodCallHandler(ttsChannel, (call) async {
      ttsCalls.add(call);
      return switch (call.method) {
        'getEngines' => engines,
        'getVoices' => voices,
        'isLanguageAvailable' => englishAvailable,
        'getDefaultEngine' => engines.firstOrNull,
        _ => 1,
      };
    });
    messenger.setMockMethodCallHandler(systemChannel, (call) async {
      systemCalls.add(call);
      if (failingSystemMethods.contains(call.method)) {
        throw PlatformException(code: 'unavailable');
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(ttsChannel, null);
    messenger.setMockMethodCallHandler(systemChannel, null);
  });

  Map<String, String> voice(
    String name,
    String locale, {
    String network = '0',
    String features = '',
  }) => {
    'name': name,
    'locale': locale,
    'network_required': network,
    'features': features,
  };

  test('no engine at all', () async {
    engines = [];
    expect(await DeviceCardSpeaker().checkVoice(), VoiceStatus.noEngine);
  });

  test('picks an installed offline en-US voice', () async {
    voices = [
      voice('pt', 'pt-BR'),
      voice('gb', 'en-GB'),
      voice('us-net', 'en-US', network: '1'),
      voice('us-missing', 'en-US', features: 'notInstalled'),
      voice('us', 'en-US'),
    ];
    expect(await DeviceCardSpeaker().checkVoice(), VoiceStatus.ready);
    final setVoice = ttsCalls.firstWhere((c) => c.method == 'setVoice');
    expect(setVoice.arguments, {'name': 'us', 'locale': 'en-US'});
  });

  test('falls back to any installed English voice', () async {
    voices = [voice('gb', 'en-GB')];
    expect(await DeviceCardSpeaker().checkVoice(), VoiceStatus.ready);
  });

  test(
    'engines that list no voices still count when they support en-US',
    () async {
      englishAvailable = true;
      expect(await DeviceCardSpeaker().checkVoice(), VoiceStatus.ready);
    },
  );

  test(
    'only voices not downloaded: needs download, and speak says so',
    () async {
      voices = [voice('us', 'en-US', features: 'notInstalled')];
      final speaker = DeviceCardSpeaker();
      expect(await speaker.checkVoice(), VoiceStatus.needsDownload);
      expect(await speaker.speak('Hello'), isFalse);
      expect(ttsCalls.where((c) => c.method == 'speak'), isEmpty);
    },
  );

  test('the result is cached until a refresh', () async {
    final speaker = DeviceCardSpeaker();
    expect(await speaker.checkVoice(), VoiceStatus.needsDownload);
    voices = [voice('us', 'en-US')];
    expect(await speaker.checkVoice(), VoiceStatus.needsDownload);
    expect(await speaker.checkVoice(refresh: true), VoiceStatus.ready);
  });

  test('a failing plugin reports unknown instead of throwing', () async {
    messenger.setMockMethodCallHandler(ttsChannel, (call) async {
      throw PlatformException(code: 'boom');
    });
    expect(await DeviceCardSpeaker().checkVoice(), VoiceStatus.unknown);
  });

  test('download opens the engine voice data screen', () async {
    expect(
      await DeviceCardSpeaker().openVoiceSetup(VoiceStatus.needsDownload),
      isTrue,
    );
    expect(systemCalls.single.method, 'installVoiceData');
    expect(systemCalls.single.arguments, {'engine': 'com.google.android.tts'});
  });

  test('no engine opens the store, then settings if the store fails', () async {
    failingSystemMethods = {'openTtsStore'};
    expect(
      await DeviceCardSpeaker().openVoiceSetup(VoiceStatus.noEngine),
      isTrue,
    );
    expect(systemCalls.map((c) => c.method), [
      'openTtsStore',
      'openTtsSettings',
    ]);
  });

  test('reports false when no screen can be opened', () async {
    failingSystemMethods = {'installVoiceData', 'openTtsSettings'};
    expect(
      await DeviceCardSpeaker().openVoiceSetup(VoiceStatus.needsDownload),
      isFalse,
    );
  });
}
