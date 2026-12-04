import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/speech_input.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../app/speech/fake_card_speaker.dart';

/// Hears [heard] (or fails with [failure]) and records the language asked.
class _FakeSpeech implements SpeechInput {
  _FakeSpeech({this.heard, this.failure});

  final String? heard;
  final SpeechFailure? failure;
  final List<SpeechLanguage> languages = [];

  @override
  Future<bool> listen({
    required void Function(String text) onText,
    required void Function(SpeechFailure? failure) onDone,
    SpeechLanguage language = SpeechLanguage.portuguese,
  }) async {
    languages.add(language);
    if (heard != null) onText(heard!);
    onDone(failure);
    return failure == null;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> openPermissionSettings() async {}
}

void main() {
  final fixedNow = DateTime(2026, 12, 4, 12);

  Future<void> startReview(
    WidgetTester tester, {
    required FakeCardSpeaker speaker,
    SpeechInput speech = const NoopSpeechInput(),
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          seed: [
            Flashcard(
              id: '0',
              front: "I'm running late",
              back: 'Estou atrasado',
              nextReviewAt: fixedNow,
            ),
            Flashcard(
              id: '1',
              front: 'See you tomorrow',
              back: 'Até amanhã',
              nextReviewAt: fixedNow,
            ),
          ],
          clock: () => fixedNow,
        ),
        clock: () => fixedNow,
        initialTabIndex: 1,
        speaker: speaker,
        speechInput: speech,
        initialProfile: const ProfileSettings(reviewMode: ReviewMode.speaking),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the Portuguese and keeps the English silent', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await startReview(tester, speaker: speaker);

    expect(find.text('Como se diz em inglês?'), findsOneWidget);
    expect(find.text('Estou atrasado'), findsOneWidget);
    expect(find.text("I'm running late"), findsNothing);
    // Automatic reading is on, but here the English is the answer.
    expect(speaker.spoken, isEmpty);
    expect(find.byTooltip('Ouvir a frase'), findsNothing);
  });

  testWidgets('saying it in English checks word by word, then plays it', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    final speech = _FakeSpeech(heard: 'I am running late');
    await startReview(tester, speaker: speaker, speech: speech);

    await tester.tap(find.text('Falar em inglês'));
    await tester.pumpAndSettle();

    expect(speech.languages, [SpeechLanguage.english]);
    // "I am" sounds like "I'm": a perfect answer.
    expect(find.text('Perfeito! Você disse tudo.'), findsOneWidget);
    expect(find.text("I'm running late"), findsOneWidget);
    expect(speaker.spoken, ["I'm running late"]);
    expect(find.text('Bom'), findsOneWidget);
  });

  testWidgets('a typed answer counts too, and the next card starts empty', (
    tester,
  ) async {
    await startReview(tester, speaker: FakeCardSpeaker(VoiceStatus.ready));

    await tester.enterText(find.byType(TextField), 'running');
    await tester.pump();
    await tester.tap(find.text('Conferir'));
    await tester.pumpAndSettle();
    expect(find.text('Você acertou 1 de 3 palavras.'), findsOneWidget);

    await tester.tap(find.text('Bom'));
    await tester.pumpAndSettle();
    expect(find.text('Até amanhã'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a small slip is "almost", not a full score', (tester) async {
    await startReview(tester, speaker: FakeCardSpeaker(VoiceStatus.ready));

    await tester.enterText(find.byType(TextField), "I'm runing late");
    await tester.pump();
    await tester.tap(find.text('Conferir'));
    await tester.pumpAndSettle();
    expect(
      find.text('Quase perfeito! Confira o que está em amarelo.'),
      findsOneWidget,
    );
  });

  testWidgets('typing clears an old recognition error', (tester) async {
    await startReview(
      tester,
      speaker: FakeCardSpeaker(VoiceStatus.ready),
      speech: _FakeSpeech(failure: SpeechFailure.noMatch),
    );
    await tester.tap(find.text('Falar em inglês'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Não entendi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'I');
    await tester.pump();
    expect(find.textContaining('Não entendi'), findsNothing);
  });

  testWidgets('nothing said: the answer shows without a score', (tester) async {
    await startReview(tester, speaker: FakeCardSpeaker(VoiceStatus.ready));

    await tester.tap(find.text('Mostrar resposta'));
    await tester.pumpAndSettle();

    expect(find.text("I'm running late"), findsOneWidget);
    expect(find.textContaining('Você acertou'), findsNothing);
    expect(find.textContaining('Dessa vez'), findsNothing);
  });

  testWidgets('works without an English voice', (tester) async {
    await startReview(
      tester,
      speaker: FakeCardSpeaker(VoiceStatus.needsDownload),
    );
    expect(find.text('Como se diz em inglês?'), findsOneWidget);
  });

  testWidgets('a failed recognition explains and lets the user type', (
    tester,
  ) async {
    await startReview(
      tester,
      speaker: FakeCardSpeaker(VoiceStatus.ready),
      speech: _FakeSpeech(failure: SpeechFailure.noMatch),
    );
    await tester.tap(find.text('Falar em inglês'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Não entendi'), findsOneWidget);
    expect(find.text('Ou digite em inglês'), findsOneWidget);
    expect(find.text('Mostrar resposta'), findsOneWidget);
  });
}
