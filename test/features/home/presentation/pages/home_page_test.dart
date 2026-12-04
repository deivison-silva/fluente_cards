import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  testWidgets(
    'shows daily summary and navigates to ReviewPage when tapping Iniciar revisão',
    (tester) async {
      final repository = InMemoryFlashcardRepository(
        seed: [
          Flashcard(
            id: '1',
            front: 'Could you walk me through this?',
            back: 'Você pode me explicar isso passo a passo?',
            tag: 'Reunião',
            nextReviewAt: fixedNow,
          ),
          Flashcard(
            id: '2',
            front: 'Already reviewed card',
            back: 'Card já revisado',
            tag: 'Tech',
            repetitions: 1,
            nextReviewAt: fixedNow.add(const Duration(days: 2)),
          ),
        ],
        clock: () => fixedNow,
      );

      await tester.pumpWidget(
        FluentCardsApp(repository: repository, clock: () => fixedNow),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 card pra hoje'), findsOneWidget);
      expect(find.text('Reunião (1)'), findsOneWidget);

      await tester.tap(find.text('Iniciar revisão'));
      await tester.pumpAndSettle();

      expect(find.text('Could you walk me through this?'), findsOneWidget);
    },
  );

  testWidgets(
    'first day: the starter deck fills the default goal, not just one batch',
    (tester) async {
      // Fresh install: 5 starter phrases are due, the goal is 10.
      final repository = InMemoryFlashcardRepository(clock: () => fixedNow);

      await tester.pumpWidget(
        FluentCardsApp(repository: repository, clock: () => fixedNow),
      );
      await tester.pumpAndSettle();

      expect(find.text('10 cards pra hoje'), findsOneWidget);

      await tester.tap(find.text('Iniciar revisão'));
      await tester.pumpAndSettle();

      expect(find.text('Card 1 de 10'), findsOneWidget);
    },
  );

  testWidgets('shows empty deck CTA and navigates to Biblioteca', (
    tester,
  ) async {
    final repository = InMemoryFlashcardRepository(
      seed: [],
      clock: () => fixedNow,
    );

    await tester.pumpWidget(
      FluentCardsApp(repository: repository, clock: () => fixedNow),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seu deck está vazio'), findsOneWidget);

    await tester.tap(find.text('Adicionar primeiro card'));
    await tester.pumpAndSettle();

    expect(find.text('Novo card'), findsOneWidget);
  });

  testWidgets('shows caught-up state when no cards are due', (tester) async {
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Future card',
          back: 'Card futuro',
          repetitions: 1,
          nextReviewAt: fixedNow.add(const Duration(days: 1)),
        ),
      ],
      clock: () => fixedNow,
    );

    await tester.pumpWidget(
      FluentCardsApp(repository: repository, clock: () => fixedNow),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tudo em dia!'), findsOneWidget);
    expect(find.text('Iniciar revisão'), findsNothing);
  });

  testWidgets('the daily goal caps the cards offered for today', (
    tester,
  ) async {
    final repository = InMemoryFlashcardRepository(
      seed: [
        for (var i = 0; i < 8; i++)
          Flashcard(
            id: '$i',
            front: 'Phrase $i',
            back: 'Frase $i',
            nextReviewAt: fixedNow,
          ),
      ],
      clock: () => fixedNow,
    );

    await tester.pumpWidget(
      FluentCardsApp(
        repository: repository,
        clock: () => fixedNow,
        initialProfile: const ProfileSettings(dailyGoal: 5),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('5 cards pra hoje'), findsOneWidget);
    expect(find.text('+3 na fila depois da meta'), findsOneWidget);

    await tester.tap(find.text('Iniciar revisão'));
    await tester.pumpAndSettle();

    expect(find.text('Card 1 de 5'), findsOneWidget);
  });
}
