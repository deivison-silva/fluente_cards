import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../app/speech/fake_card_speaker.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  Future<void> startReview(
    WidgetTester tester,
    FakeCardSpeaker speaker, {
    ProfileSettings profile = const ProfileSettings(),
  }) async {
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          seed: [
            for (var i = 0; i < 2; i++)
              Flashcard(
                id: '$i',
                front: 'Phrase $i',
                back: 'Frase $i',
                nextReviewAt: fixedNow,
              ),
          ],
          clock: () => fixedNow,
        ),
        clock: () => fixedNow,
        initialTabIndex: 1,
        speaker: speaker,
        initialProfile: profile,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> chooseMode(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('Modo de revisão'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('listening mode hides the phrase until the answer', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await startReview(
      tester,
      speaker,
      // Plays even with automatic reading off: the sound is the question.
      profile: const ProfileSettings(
        reviewMode: ReviewMode.listening,
        autoSpeak: false,
      ),
    );

    expect(speaker.spoken, ['Phrase 0']);
    expect(find.text('Ouça e tente entender'), findsOneWidget);
    expect(find.text('Phrase 0'), findsNothing);

    await tester.tap(find.text('Ouvir de novo'));
    await tester.tap(find.text('Devagar'));
    await tester.pumpAndSettle();
    expect(speaker.spoken, ['Phrase 0', 'Phrase 0', 'Phrase 0']);
    expect(speaker.rates.last, VoicePace.slowerRate);

    await tester.tap(find.text('Mostrar resposta'));
    await tester.pumpAndSettle();
    expect(find.text('Phrase 0'), findsOneWidget);
    expect(find.text('Frase 0'), findsOneWidget);
  });

  testWidgets('the mode menu switches to listening mid-card and plays', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await startReview(
      tester,
      speaker,
      profile: const ProfileSettings(autoSpeak: false),
    );
    expect(find.text('Phrase 0'), findsOneWidget);
    expect(speaker.spoken, isEmpty);

    await chooseMode(tester, 'Escuta');
    expect(find.text('Ouça e tente entender'), findsOneWidget);
    expect(speaker.spoken, ['Phrase 0']);

    await chooseMode(tester, 'Leitura');
    expect(find.text('Phrase 0'), findsOneWidget);
  });

  testWidgets('without a voice the text shows anyway', (tester) async {
    final speaker = FakeCardSpeaker(VoiceStatus.needsDownload);
    await startReview(
      tester,
      speaker,
      profile: const ProfileSettings(reviewMode: ReviewMode.listening),
    );
    expect(find.text('Ouça e tente entender'), findsNothing);
    expect(find.text('Phrase 0'), findsOneWidget);
  });

  testWidgets('reads at the chosen speed; "devagar" goes slower', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await startReview(
      tester,
      speaker,
      profile: const ProfileSettings(voicePace: VoicePace.natural),
    );
    expect(speaker.rates, [VoicePace.natural.rate]);

    await tester.tap(find.byTooltip('Ouvir devagar'));
    await tester.pumpAndSettle();
    expect(speaker.rates.last, VoicePace.slowerRate);
  });

  group('dictation', () {
    testWidgets('type what you heard, then see word by word', (tester) async {
      final speaker = FakeCardSpeaker(VoiceStatus.ready);
      await startReview(
        tester,
        speaker,
        profile: const ProfileSettings(reviewMode: ReviewMode.dictation),
      );
      expect(speaker.spoken, ['Phrase 0']);
      expect(find.text('Escreva o que ouviu'), findsOneWidget);
      expect(find.text('Phrase 0'), findsNothing);

      await tester.enterText(find.byType(TextField), 'phrase');
      await tester.tap(find.text('Conferir'));
      await tester.pumpAndSettle();

      expect(find.text('Você ouviu 1 de 2 palavras.'), findsOneWidget);
      expect(find.text('faltou'), findsOneWidget);
      expect(find.text('Phrase 0'), findsOneWidget);
      expect(find.text('Bom'), findsOneWidget);
    });

    testWidgets('a perfect answer; the next card starts empty', (tester) async {
      final speaker = FakeCardSpeaker(VoiceStatus.ready);
      await startReview(
        tester,
        speaker,
        profile: const ProfileSettings(reviewMode: ReviewMode.dictation),
      );
      await tester.enterText(find.byType(TextField), 'phrase zero');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Perfeito! Você ouviu tudo.'), findsOneWidget);

      await tester.tap(find.text('Bom'));
      await tester.pumpAndSettle();
      expect(find.text('Escreva o que ouviu'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('without a voice it falls back to reading', (tester) async {
      await startReview(
        tester,
        FakeCardSpeaker(VoiceStatus.needsDownload),
        profile: const ProfileSettings(reviewMode: ReviewMode.dictation),
      );
      expect(find.text('Phrase 0'), findsOneWidget);
      expect(find.text('Mostrar resposta'), findsOneWidget);
    });
  });
}
