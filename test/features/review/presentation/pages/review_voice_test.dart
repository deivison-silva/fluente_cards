import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/voice_help.dart';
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
    bool autoSpeak = true,
  }) async {
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          seed: [
            for (var i = 0; i < 3; i++)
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
        initialProfile: ProfileSettings(autoSpeak: autoSpeak),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> rateGood(WidgetTester tester) async {
    await tester.tap(find.text('Mostrar resposta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bom'));
    await tester.pumpAndSettle();
  }

  testWidgets('reads each card aloud when it shows up', (tester) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await startReview(tester, speaker);
    expect(speaker.spoken, ['Phrase 0']);

    await rateGood(tester);
    expect(speaker.spoken, ['Phrase 0', 'Phrase 1']);

    await tester.tap(find.byTooltip('Ouvir a frase'));
    await tester.pumpAndSettle();
    expect(speaker.spoken.last, 'Phrase 1');
  });

  testWidgets('without a voice: one warning per session, dimmed button', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.needsDownload);
    await startReview(tester, speaker);

    expect(find.text(VoiceHelp.reviewWarning), findsOneWidget);
    expect(find.byTooltip('Sem voz em inglês'), findsOneWidget);

    // Let the warning go away, then move on: it must not come back.
    // (its timer starts once the entrance animation is over)
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text(VoiceHelp.reviewWarning), findsNothing);
    await rateGood(tester);
    expect(find.text(VoiceHelp.reviewWarning), findsNothing);

    // A tap on the dimmed button always explains, and leads to the fix.
    await tester.tap(find.byTooltip('Sem voz em inglês'));
    await tester.pumpAndSettle();
    expect(find.text(VoiceHelp.reviewWarning), findsOneWidget);
    await tester.tap(find.text('Configurar'));
    await tester.pumpAndSettle();
    expect(speaker.setupOpened, [VoiceStatus.needsDownload]);
  });

  testWidgets('auto speak off: no warning, button still dimmed', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.noEngine);
    await startReview(tester, speaker, autoSpeak: false);

    expect(find.text(VoiceHelp.reviewWarning), findsNothing);
    expect(find.byTooltip('Sem voz em inglês'), findsOneWidget);
  });

  testWidgets('voice installed while away: picked up on return', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.needsDownload);
    await startReview(tester, speaker);
    expect(speaker.spoken, isEmpty);

    speaker.status = VoiceStatus.ready;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(speaker.spoken, ['Phrase 0']);
    expect(find.byTooltip('Ouvir a frase'), findsOneWidget);
  });
}
