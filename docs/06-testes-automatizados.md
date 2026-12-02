# Etapa 6 — Testes Automatizados (11 Testes)

Cobrimos 3 níveis complementares de teste:
1. **Testes unitários de domínio (6 testes):** regras matemáticas e bordas do algoritmo SM-2.
2. **Testes de estado com `bloc_test` (4 testes):** transições de estado do `ReviewCubit` (vazio, erro, fluxo completo e trava antes de revelar).
3. **Widget test ponta a ponta (1 teste):** interação real do usuário na `ReviewPage`.

---

## 1. Testes Unitários do Algoritmo SM-2

**Arquivo:** `test/features/cards/domain/spaced_repetition_test.dart`

Observe como `clock: () => fixedNow` torna todas as comparações de `nextReviewAt` exatas e determinísticas.

```dart
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);
  late SpacedRepetitionScheduler scheduler;

  setUp(() {
    scheduler = SpacedRepetitionScheduler(clock: () => fixedNow);
  });

  Flashcard buildCard({
    int repetitions = 0,
    int intervalDays = 0,
    double easeFactor = 2.5,
  }) {
    return Flashcard(
      id: 'card-1',
      front: 'Follow through',
      back: 'Levar até o fim',
      repetitions: repetitions,
      intervalDays: intervalDays,
      easeFactor: easeFactor,
      nextReviewAt: fixedNow,
    );
  }

  group('SpacedRepetitionScheduler', () {
    test('schedules 1 day ahead on first good review', () {
      final result = scheduler.schedule(buildCard(), ReviewRating.good);

      expect(result.repetitions, 1);
      expect(result.intervalDays, 1);
      expect(result.easeFactor, 2.5);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 1)));
    });

    test('schedules 4 days ahead and increases ease on first easy review', () {
      final result = scheduler.schedule(buildCard(), ReviewRating.easy);

      expect(result.repetitions, 1);
      expect(result.intervalDays, 4);
      expect(result.easeFactor, closeTo(2.65, 0.001));
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 4)));
    });

    test('schedules 6 days ahead on second good review', () {
      final card = buildCard(repetitions: 1, intervalDays: 1);
      final result = scheduler.schedule(card, ReviewRating.good);

      expect(result.repetitions, 2);
      expect(result.intervalDays, 6);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 6)));
    });

    test('multiplies interval by easeFactor on third+ good review', () {
      final card = buildCard(repetitions: 2, intervalDays: 6, easeFactor: 2.5);
      final result = scheduler.schedule(card, ReviewRating.good);

      expect(result.repetitions, 3);
      expect(result.intervalDays, 15);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 15)));
    });

    test('resets repetitions and lowers ease factor on again rating', () {
      final card = buildCard(repetitions: 4, intervalDays: 20, easeFactor: 2.5);
      final result = scheduler.schedule(card, ReviewRating.again);

      expect(result.repetitions, 0);
      expect(result.intervalDays, 1);
      expect(result.easeFactor, closeTo(2.3, 0.001));
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 1)));
    });

    test('never lowers ease factor below minEaseFactor', () {
      final card = buildCard(
        repetitions: 2,
        intervalDays: 6,
        easeFactor: SpacedRepetitionScheduler.minEaseFactor,
      );
      final result = scheduler.schedule(card, ReviewRating.again);

      expect(result.easeFactor, SpacedRepetitionScheduler.minEaseFactor);
    });
  });
}
```

---

## 2. Testes do `ReviewCubit` (`bloc_test`)

**Arquivo:** `test/features/review/presentation/cubit/review_cubit_test.dart`

Note que usamos um *fake* simples (`_FailingFlashcardRepository`) para testar o caminho de erro sem depender de bibliotecas de mock complexas.

```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_cubit.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingFlashcardRepository implements FlashcardRepository {
  @override
  Future<void> deleteCard(String id) async => throw Exception('db error');

  @override
  Future<List<Flashcard>> getAllCards() async => throw Exception('db error');

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) async =>
      throw Exception('db error');

  @override
  Future<void> saveCard(Flashcard card) async => throw Exception('db error');
}

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  final sampleCards = [
    Flashcard(
      id: '1',
      front: 'Follow through',
      back: 'Levar até o fim',
      nextReviewAt: fixedNow,
    ),
    Flashcard(
      id: '2',
      front: 'Walk me through',
      back: 'Explique passo a passo',
      nextReviewAt: fixedNow,
    ),
  ];

  group('ReviewCubit', () {
    blocTest<ReviewCubit, ReviewState>(
      'emits [ReviewLoading, ReviewEmpty] when there are no due cards',
      build: () => ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      ),
      act: (cubit) => cubit.loadDueCards(),
      expect: () => const [ReviewLoading(), ReviewEmpty()],
    );

    blocTest<ReviewCubit, ReviewState>(
      'emits [ReviewLoading, ReviewFailure] when repository throws',
      build: () => ReviewCubit(
        repository: _FailingFlashcardRepository(),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      ),
      act: (cubit) => cubit.loadDueCards(),
      expect: () => const [
        ReviewLoading(),
        ReviewFailure(
          message: 'Não foi possível carregar os cards de revisão.',
        ),
      ],
    );

    blocTest<ReviewCubit, ReviewState>(
      'loads cards, reveals answer, advances queue, and completes session',
      build: () => ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: sampleCards,
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      ),
      act: (cubit) async {
        await cubit.loadDueCards();
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.good);
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.easy);
      },
      expect: () => [
        const ReviewLoading(),
        ReviewInProgress(
          queue: sampleCards,
          currentIndex: 0,
          isAnswerVisible: false,
        ),
        ReviewInProgress(
          queue: sampleCards,
          currentIndex: 0,
          isAnswerVisible: true,
        ),
        ReviewInProgress(
          queue: sampleCards,
          currentIndex: 1,
          isAnswerVisible: false,
        ),
        ReviewInProgress(
          queue: sampleCards,
          currentIndex: 1,
          isAnswerVisible: true,
        ),
        const ReviewCompleted(reviewedCount: 2),
      ],
    );

    blocTest<ReviewCubit, ReviewState>(
      'ignores rating before answer is revealed',
      build: () => ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: [sampleCards.first],
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      ),
      act: (cubit) async {
        await cubit.loadDueCards();
        await cubit.rateCurrentCard(ReviewRating.good);
      },
      expect: () => [
        const ReviewLoading(),
        ReviewInProgress(
          queue: [sampleCards.first],
          currentIndex: 0,
          isAnswerVisible: false,
        ),
      ],
    );
  });
}
```

---

## 3. Widget Test da `ReviewPage`

**Arquivo:** `test/features/review/presentation/pages/review_page_test.dart`

Valida o fluxo completo na tela: renderização da frente do card, resposta oculta inicialmente, toque em **"Mostrar resposta"**, exibição do verso, toque em **"Bom"** e tela final de sessão concluída.

```dart
import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reveals answer and completes a single-card review session', (
    tester,
  ) async {
    final fixedNow = DateTime(2026, 11, 24, 12);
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

    await tester.pumpWidget(FluentCardsApp(repository: repository));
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

    expect(find.text('Sessão concluída! 1 cards revisados.'), findsOneWidget);
  });
}
```

---

## Checklist da Etapa 6

- [ ] `test/features/cards/domain/spaced_repetition_test.dart` criado
- [ ] `test/features/review/presentation/cubit/review_cubit_test.dart` criado
- [ ] `test/features/review/presentation/pages/review_page_test.dart` criado

---

## Conteúdos Complementares

- [Flutter Cookbook — Introdução a Testes Unitários](https://docs.flutter.dev/cookbook/testing/unit/introduction) — base oficial para testar regras de negócio em Dart puro.
- [Flutter Cookbook — Introdução a Widget Tests](https://docs.flutter.dev/cookbook/testing/widget/introduction) — como funcionam `testWidgets`, `pumpWidget`, `pumpAndSettle` e `find`.
- [BLoC Library — Testing (`bloc_test`)](https://bloclibrary.dev/testing/) — guia oficial para testar `Cubit` com `build`, `act` e `expect`.
- [Flutter Testing Overview](https://docs.flutter.dev/testing/overview) — pirâmide de testes e trade-offs entre unit, widget e integration tests.

**Próxima etapa:** [07-ci-readme-e-validacao.md](07-ci-readme-e-validacao.md)
