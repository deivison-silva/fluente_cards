import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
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

  testWidgets('listening mode hides the phrase until the answer', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await startReview(
      tester,
      speaker,
      // Plays even with automatic reading off: the sound is the question.
      profile: const ProfileSettings(listeningMode: true, autoSpeak: false),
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

  testWidgets('the headphones button switches it on mid-card and plays', (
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

    await tester.tap(find.byTooltip('Ligar modo escuta'));
    await tester.pumpAndSettle();
    expect(find.text('Ouça e tente entender'), findsOneWidget);
    expect(speaker.spoken, ['Phrase 0']);

    await tester.tap(find.byTooltip('Desligar modo escuta'));
    await tester.pumpAndSettle();
    expect(find.text('Phrase 0'), findsOneWidget);
  });

  testWidgets('without a voice the text shows anyway', (tester) async {
    final speaker = FakeCardSpeaker(VoiceStatus.needsDownload);
    await startReview(
      tester,
      speaker,
      profile: const ProfileSettings(listeningMode: true),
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
}
