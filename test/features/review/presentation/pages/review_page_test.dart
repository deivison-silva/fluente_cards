import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SaveFailingFlashcardRepository extends InMemoryFlashcardRepository {
  _SaveFailingFlashcardRepository({super.seed, super.clock});

  @override
  Future<void> saveCard(Flashcard card) async => throw Exception('db error');
}

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  testWidgets('reveals answer and completes a single-card review session', (
    tester,
  ) async {
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Could you walk me through this?',
          back: 'Você pode me explicar isso passo a passo?',
          tag: 'Reunião',
          nextReviewAt: fixedNow,
        ),
      ],
      clock: () => fixedNow,
    );

    await tester.pumpWidget(
      FluentCardsApp(repository: repository, initialTabIndex: 1),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could you walk me through this?'), findsOneWidget);
    expect(
      find.text('Você pode me explicar isso passo a passo?'),
      findsNothing,
    );

    await tester.tap(find.text('Mostrar resposta'));
    await tester.pumpAndSettle();

    expect(
      find.text('Você pode me explicar isso passo a passo?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Bom'));
    await tester.pumpAndSettle();

    expect(find.text('Sessão concluída! 1 card revisado.'), findsOneWidget);
  });

  testWidgets(
    'long text and tag fit a 360x640 screen with a 1.3x system font',
    (tester) async {
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(360, 640) * 3.0;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final repository = InMemoryFlashcardRepository(
        seed: [
          Flashcard(
            id: '1',
            front:
                'Could you walk me through how this endpoint handles '
                'authentication and retries when the upstream service '
                'times out?',
            back:
                'Você poderia me explicar passo a passo como esse endpoint '
                'lida com autenticação e novas tentativas quando o serviço '
                'upstream excede o tempo limite?',
            tag: 'Reuniões com o time de produto e engenharia',
            nextReviewAt: fixedNow,
          ),
        ],
        clock: () => fixedNow,
      );

      await tester.pumpWidget(
        FluentCardsApp(
          repository: repository,
          clock: () => fixedNow,
          initialTabIndex: 1,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mostrar resposta'));
      await tester.pumpAndSettle();

      // A RenderFlex overflow would be reported as an exception.
      expect(tester.takeException(), isNull);
      expect(find.text('Bom'), findsOneWidget);
    },
  );

  testWidgets('shows an inline error and keeps the session when save fails', (
    tester,
  ) async {
    final repository = _SaveFailingFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Follow through',
          back: 'Levar até o fim',
          nextReviewAt: fixedNow,
        ),
      ],
      clock: () => fixedNow,
    );

    await tester.pumpWidget(
      FluentCardsApp(repository: repository, initialTabIndex: 1),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mostrar resposta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bom'));
    await tester.pumpAndSettle();

    expect(
      find.text('Erro ao salvar sua avaliação. Tente novamente.'),
      findsOneWidget,
    );
    // The card stays on screen instead of being replaced by an error view.
    expect(find.text('Follow through'), findsOneWidget);
  });
}
