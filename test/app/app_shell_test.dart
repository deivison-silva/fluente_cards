import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sends the app to the background and brings it back, in the order Android
/// reports it (resumed → inactive → hidden → paused → back again).
Future<void> _goToBackgroundAndReturn(WidgetTester tester) async {
  for (final state in const [
    AppLifecycleState.resumed,
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Início refreshes when the app returns from the background', (
    tester,
  ) async {
    var now = DateTime(2026, 11, 24, 21);
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Keep me posted',
          back: 'Me mantenha informado',
          repetitions: 1,
          nextReviewAt: DateTime(2026, 11, 25, 9),
        ),
      ],
      clock: () => now,
    );

    await tester.pumpWidget(
      FluentCardsApp(repository: repository, clock: () => now),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tudo em dia!'), findsOneWidget);

    // The app stays in the background overnight.
    now = DateTime(2026, 11, 25, 10);
    await _goToBackgroundAndReturn(tester);

    expect(find.text('1 card pra hoje'), findsOneWidget);
  });

  testWidgets('returning to the app keeps a review session in progress', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 24, 12);
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Follow through',
          back: 'Levar até o fim',
          nextReviewAt: now,
        ),
        Flashcard(
          id: '2',
          front: 'Walk me through',
          back: 'Explique passo a passo',
          nextReviewAt: now,
        ),
      ],
      clock: () => now,
    );

    await tester.pumpWidget(
      FluentCardsApp(
        repository: repository,
        clock: () => now,
        initialTabIndex: 1,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mostrar resposta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bom'));
    await tester.pumpAndSettle();
    expect(find.text('Card 2 de 2'), findsOneWidget);

    await _goToBackgroundAndReturn(tester);

    expect(find.text('Card 2 de 2'), findsOneWidget);
  });

  testWidgets('Android back on Biblioteca returns to Início', (tester) async {
    final now = DateTime(2026, 11, 24, 12);
    final repository = InMemoryFlashcardRepository(seed: [], clock: () => now);

    await tester.pumpWidget(
      FluentCardsApp(
        repository: repository,
        clock: () => now,
        initialTabIndex: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Seu deck está vazio'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Seu deck está vazio'), findsOneWidget);
  });
}
