import 'package:fluent_cards/app/copy/fun_copy.dart';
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

    // No miss: a "perfect" title, the summary and the new streak.
    expect(find.text('1 card revisado'), findsOneWidget);
    expect(find.text('1 acerto'), findsOneWidget);
    expect(find.text('Perfeito! Nem suou 😎'), findsOneWidget);
    expect(
      find.text('Sequência começou! Volta amanhã pra manter 🔥'),
      findsOneWidget,
    );
    expect(find.text('Faltam 9 cards pra meta de hoje 👀'), findsOneWidget);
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

      // The answer does not fit: the card shows there is more below,
      // instead of looking cut off.
      const moreBelow = ValueKey('card-more-below');
      const moreAbove = ValueKey('card-more-above');
      expect(find.byKey(moreBelow), findsOneWidget);
      expect(find.byKey(moreAbove), findsNothing);

      // Scrolled to the end: nothing hidden below, the top shows more.
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(moreBelow), findsNothing);
      expect(find.byKey(moreAbove), findsOneWidget);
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

  testWidgets('a miss shows an encouraging cheer on the next card', (
    tester,
  ) async {
    final repository = InMemoryFlashcardRepository(
      seed: [
        for (final id in ['1', '2'])
          Flashcard(
            id: id,
            front: 'Front $id',
            back: 'Back $id',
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
    await tester.tap(find.text('Errei'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.byWidgetPredicate(
        (w) => w is Text && FunCopy.missCheers.contains(w.data),
      ),
      findsOneWidget,
    );

    // It fades away by itself.
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && FunCopy.missCheers.contains(w.data),
      ),
      findsNothing,
    );
  });

  testWidgets('empty review tells when the next card is ready', (tester) async {
    final now = DateTime.now();
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Later',
          back: 'Depois',
          repetitions: 1,
          nextReviewAt: now.add(const Duration(minutes: 30)),
        ),
      ],
      clock: () => now,
    );
    await tester.pumpWidget(
      FluentCardsApp(repository: repository, initialTabIndex: 1),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('O próximo card fica pronto em '),
      findsOneWidget,
    );

    // Each fruitless refresh answers with a different line.
    await tester.tap(find.text('Atualizar'));
    await tester.pumpAndSettle();
    final first = FunCopy.nothingNew(0);
    expect(find.text(first), findsOneWidget);
    await tester.tap(find.text('Atualizar'));
    await tester.pumpAndSettle();
    expect(find.text(first), findsNothing);
    expect(find.text(FunCopy.nothingNew(1)), findsOneWidget);
  });

  testWidgets('empty review loads the next card by itself when it is due', (
    tester,
  ) async {
    final start = DateTime.now();
    var repoNow = start;
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Soon',
          back: 'Logo',
          repetitions: 1,
          nextReviewAt: start.add(const Duration(seconds: 30)),
        ),
      ],
      clock: () => repoNow,
    );
    await tester.pumpWidget(
      FluentCardsApp(repository: repository, initialTabIndex: 1),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('O próximo card fica pronto em instantes.'),
      findsOneWidget,
    );

    // Time passes with the screen open: no tap needed.
    repoNow = start.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 32));
    await tester.pumpAndSettle();

    expect(find.text('Soon'), findsOneWidget);
    expect(find.text('Mostrar resposta'), findsOneWidget);
  });
}
