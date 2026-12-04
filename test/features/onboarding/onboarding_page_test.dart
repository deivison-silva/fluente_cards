import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/onboarding/presentation/onboarding_page.dart';
import 'package:fluent_cards/features/profile/data/in_memory_profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/speech/fake_card_speaker.dart';
import '../notifications/reminder_scheduler_test.dart' show FakeNotifier;

void main() {
  final fixedNow = DateTime(2026, 12, 4, 9);

  Future<InMemoryProfileStore> launch(
    WidgetTester tester, {
    bool showOnboarding = true,
    CardSpeaker speaker = const NoopCardSpeaker(),
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = InMemoryProfileStore();
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        ),
        clock: () => fixedNow,
        profileStore: store,
        notifier: FakeNotifier(),
        speaker: speaker,
        showOnboarding: showOnboarding,
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('a fresh install walks through the tour, then Início', (
    tester,
  ) async {
    final store = await launch(tester);

    expect(
      find.text('O inglês da daily, do code review e das reuniões'),
      findsOneWidget,
    );
    expect(find.text('Combina com você se…'), findsOneWidget);

    for (final title in [
      'Crie cards falando português',
      'Ouça e veja como se fala',
      'Revise na hora certa',
      'Um pouco por dia, todo dia',
    ]) {
      await tester.tap(find.text('Próximo'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    }

    await tester.tap(find.text('Começar'));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsNothing);
    expect(find.byTooltip('Perfil'), findsOneWidget);
    expect((await store.load()).onboardingSeen, isTrue);
  });

  testWidgets('skipping also marks the tour as seen', (tester) async {
    final store = await launch(tester);

    await tester.tap(find.text('Pular'));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsNothing);
    expect((await store.load()).onboardingSeen, isTrue);
  });

  testWidgets('no tour once it was seen', (tester) async {
    await launch(tester, showOnboarding: false);
    expect(find.byType(OnboardingPage), findsNothing);
  });

  testWidgets('the pronunciation page plays the sample phrase', (tester) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await launch(tester, speaker: speaker);
    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ouvir'));
    await tester.pump();
    expect(speaker.spoken, [OnboardingPage.samplePhrase]);
  });

  testWidgets('the last page turns reminders on', (tester) async {
    final store = await launch(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Próximo'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Ativar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Lembretes ligados'), findsOneWidget);
    expect((await store.load()).notificationsEnabled, isTrue);
  });

  testWidgets('Perfil › Sobre reopens the tour', (tester) async {
    await launch(tester, showOnboarding: false);
    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Como usar o app'), 200);
    await tester.tap(find.text('Como usar o app'));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsOneWidget);

    await tester.tap(find.text('Pular'));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage), findsNothing);
    expect(find.text('Como usar o app'), findsOneWidget);
  });
}
