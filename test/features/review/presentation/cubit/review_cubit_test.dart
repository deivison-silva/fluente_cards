import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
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

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async => throw Exception('db error');

  @override
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  }) async => throw Exception('db error');

  @override
  Future<void> deleteReview(int reviewId) async => throw Exception('db error');

  @override
  Future<List<DateTime>> getReviewTimestamps() async =>
      throw Exception('db error');

  @override
  Future<List<ReviewLog>> getReviewLogs() async => throw Exception('db error');
}

class _FailingOnceSaveRepository implements FlashcardRepository {
  _FailingOnceSaveRepository(this._seed, {required this.clock});

  final List<Flashcard> _seed;
  final DateTime Function() clock;
  int saveAttempts = 0;
  final List<Flashcard> _cards = [];

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) async {
    _cards.addAll(_seed);
    return _seed.where((card) => card.isDueAt(reference ?? clock())).toList();
  }

  @override
  Future<List<Flashcard>> getAllCards() async => List.unmodifiable(_cards);

  @override
  Future<void> saveCard(Flashcard card) async {
    saveAttempts++;
    if (saveAttempts == 1) {
      throw Exception('transient save error');
    }
    final index = _cards.indexWhere((item) => item.id == card.id);
    if (index == -1) {
      _cards.add(card);
    } else {
      _cards[index] = card;
    }
  }

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async {
    for (final card in cards) {
      await saveCard(card);
    }
    return 0;
  }

  @override
  Future<void> deleteCard(String id) async =>
      _cards.removeWhere((card) => card.id == id);

  @override
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  }) async => 1;

  @override
  Future<void> deleteReview(int reviewId) async {}

  @override
  Future<List<DateTime>> getReviewTimestamps() async => const [];

  @override
  Future<List<ReviewLog>> getReviewLogs() async => const [];
}

/// In-memory repository whose writes can be held open or forced to fail.
class _ControllableRepository extends InMemoryFlashcardRepository {
  _ControllableRepository({super.seed, super.clock});

  Completer<void>? saveGate;
  bool failSaves = false;

  @override
  Future<void> saveCard(Flashcard card) async {
    if (failSaves) throw Exception('db error');
    final gate = saveGate;
    if (gate != null) await gate.future;
    return super.saveCard(card);
  }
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
      'reloading a session in progress shows no spinner and starts afresh',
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
        await cubit.loadDueCards();
      },
      skip: 3,
      expect: () => [
        isA<ReviewInProgress>()
            .having((s) => s.currentIndex, 'currentIndex', 0)
            .having((s) => s.isAnswerVisible, 'isAnswerVisible', false)
            .having((s) => s.session, 'session', 2),
      ],
    );

    blocTest<ReviewCubit, ReviewState>(
      'reloading an unchanged session keeps it on screen',
      build: () => ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: sampleCards,
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      ),
      act: (cubit) async {
        await cubit.loadDueCards();
        await cubit.loadDueCards();
      },
      expect: () => [
        const ReviewLoading(),
        isA<ReviewInProgress>().having((s) => s.session, 'session', 1),
      ],
    );

    blocTest<ReviewCubit, ReviewState>(
      'reloading the empty screen shows no spinner',
      build: () => ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      ),
      seed: () => const ReviewEmpty(),
      act: (cubit) => cubit.loadDueCards(),
      expect: () => const <ReviewState>[],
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
          canUndo: true,
          lastRating: ReviewRating.good,
          combo: 1,
          correctCount: 1,
        ),
        ReviewInProgress(
          queue: sampleCards,
          currentIndex: 1,
          isAnswerVisible: true,
          canUndo: true,
          lastRating: ReviewRating.good,
          combo: 1,
          correctCount: 1,
        ),
        // Both ratings counted; one review stored per card today.
        const ReviewCompleted(
          reviewedCount: 2,
          canUndo: true,
          correctCount: 2,
          streakDays: 1,
          reviewedToday: 2,
        ),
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

    test(
      'keeps the session when saving a rating fails and lets it retry',
      () async {
        final repository = _FailingOnceSaveRepository([
          sampleCards.first,
        ], clock: () => fixedNow);
        final cubit = ReviewCubit(
          repository: repository,
          scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
        );
        addTearDown(cubit.close);

        await cubit.loadDueCards();
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.good); // fails, keeps session

        expect(
          cubit.state,
          isA<ReviewInProgress>().having(
            (s) => s.errorMessage,
            'errorMessage',
            'Erro ao salvar sua avaliação. Tente novamente.',
          ),
        );

        await cubit.rateCurrentCard(ReviewRating.good); // retry succeeds
        expect(
          cubit.state,
          const ReviewCompleted(
            reviewedCount: 1,
            canUndo: true,
            correctCount: 1,
            againCount: 0,
            streakDays: 0,
            reviewedToday: 0,
          ),
        );
        expect(repository.saveAttempts, 2);
      },
    );

    test(
      'undoLastRating restores previous card state and reopens card',
      () async {
        final repository = InMemoryFlashcardRepository(
          seed: [sampleCards.first],
          clock: () => fixedNow,
        );
        final cubit = ReviewCubit(
          repository: repository,
          scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
        );
        addTearDown(cubit.close);

        await cubit.loadDueCards();
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.easy);

        expect(
          cubit.state,
          const ReviewCompleted(
            reviewedCount: 1,
            canUndo: true,
            correctCount: 1,
            againCount: 0,
            streakDays: 1,
            reviewedToday: 1,
          ),
        );
        expect((await repository.getAllCards()).single.repetitions, 1);

        await cubit.undoLastRating();

        expect(
          cubit.state,
          ReviewInProgress(
            queue: [sampleCards.first],
            currentIndex: 0,
            isAnswerVisible: true,
            canUndo: false,
          ),
        );
        expect((await repository.getAllCards()).single, sampleCards.first);
        expect(await repository.getReviewTimestamps(), isEmpty);
      },
    );

    test('undo then re-rate records a single review', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [sampleCards.first],
        clock: () => fixedNow,
      );
      final cubit = ReviewCubit(
        repository: repository,
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      );
      addTearDown(cubit.close);

      await cubit.loadDueCards();
      cubit.revealAnswer();
      await cubit.rateCurrentCard(ReviewRating.good);
      await cubit.undoLastRating();
      await cubit.rateCurrentCard(ReviewRating.easy);

      expect(await repository.getReviewTimestamps(), [fixedNow]);
    });

    test(
      'requeues a card rated again while in intraday learning steps',
      () async {
        final repository = InMemoryFlashcardRepository(
          seed: [sampleCards.first],
          clock: () => fixedNow,
        );
        final cubit = ReviewCubit(
          repository: repository,
          scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
        );
        addTearDown(cubit.close);

        await cubit.loadDueCards();

        // 1st miss: 10 min step -> card comes back at the end of the queue.
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.again);
        var state = cubit.state as ReviewInProgress;
        expect(state.totalCards, 2);
        expect(state.currentIndex, 1);
        expect(state.currentCard.id, '1');
        expect(state.currentCard.lapses, 1);
        expect(state.isAnswerVisible, isFalse);

        // 2nd miss: 1 h step -> requeued again.
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.again);
        state = cubit.state as ReviewInProgress;
        expect(state.totalCards, 3);
        expect(state.currentCard.lapses, 2);

        // 3rd miss: falls back to the daily cycle -> session ends.
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.again);
        expect(
          cubit.state,
          const ReviewCompleted(
            reviewedCount: 1,
            canUndo: true,
            correctCount: 0,
            againCount: 3,
            streakDays: 1,
            reviewedToday: 3,
          ),
        );
        expect(
          (await repository.getAllCards()).single.nextReviewAt,
          fixedNow.add(const Duration(days: 1)),
        );
      },
    );

    test(
      'with a real-like advancing clock the third miss still ends the session',
      () async {
        // DateTime.now() moves on between scheduling and the queue decision
        // (there are DB writes in between); simulate it with 1 ms per read.
        var ticks = 0;
        DateTime advancingClock() =>
            fixedNow.add(Duration(milliseconds: ticks++));

        final repository = InMemoryFlashcardRepository(
          seed: [sampleCards.first],
          clock: advancingClock,
        );
        final cubit = ReviewCubit(
          repository: repository,
          scheduler: SpacedRepetitionScheduler(clock: advancingClock),
        );
        addTearDown(cubit.close);

        await cubit.loadDueCards();
        for (var miss = 1; miss <= 3; miss++) {
          cubit.revealAnswer();
          await cubit.rateCurrentCard(ReviewRating.again);
        }

        expect(
          cubit.state,
          const ReviewCompleted(
            reviewedCount: 1,
            canUndo: true,
            correctCount: 0,
            againCount: 3,
            streakDays: 1,
            reviewedToday: 3,
          ),
        );
        final saved = (await repository.getAllCards()).single;
        expect(saved.lapses, 3);
        expect(await repository.getReviewTimestamps(), hasLength(3));
      },
    );

    test('a mature card rated again is not requeued in the session', () async {
      final matureCard = Flashcard(
        id: 'mature',
        front: 'Circle back',
        back: 'Retomar o assunto',
        repetitions: 4,
        intervalDays: 20,
        nextReviewAt: fixedNow,
      );
      final repository = InMemoryFlashcardRepository(
        seed: [matureCard],
        clock: () => fixedNow,
      );
      final cubit = ReviewCubit(
        repository: repository,
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      );
      addTearDown(cubit.close);

      await cubit.loadDueCards();
      cubit.revealAnswer();
      await cubit.rateCurrentCard(ReviewRating.again);

      expect(
        cubit.state,
        const ReviewCompleted(
          reviewedCount: 1,
          canUndo: true,
          correctCount: 0,
          againCount: 1,
          streakDays: 1,
          reviewedToday: 1,
        ),
      );
      expect(
        (await repository.getAllCards()).single.nextReviewAt,
        fixedNow.add(SpacedRepetitionScheduler.againFallbackDaily),
      );
    });

    test('does not requeue a card rated good', () async {
      final cubit = ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: [sampleCards.first],
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      );
      addTearDown(cubit.close);

      await cubit.loadDueCards();
      cubit.revealAnswer();
      await cubit.rateCurrentCard(ReviewRating.good);

      expect(
        cubit.state,
        const ReviewCompleted(
          reviewedCount: 1,
          canUndo: true,
          correctCount: 1,
          againCount: 0,
          streakDays: 1,
          reviewedToday: 1,
        ),
      );
    });

    test('undo after a requeued again restores the original queue', () async {
      final cubit = ReviewCubit(
        repository: InMemoryFlashcardRepository(
          seed: [sampleCards.first],
          clock: () => fixedNow,
        ),
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      );
      addTearDown(cubit.close);

      await cubit.loadDueCards();
      cubit.revealAnswer();
      await cubit.rateCurrentCard(ReviewRating.again);
      await cubit.undoLastRating();

      expect(
        cubit.state,
        ReviewInProgress(
          queue: [sampleCards.first],
          currentIndex: 0,
          isAnswerVisible: true,
        ),
      );
    });

    test('ignores a second rating while the first is still saving', () async {
      final repository = _ControllableRepository(
        seed: [sampleCards.first],
        clock: () => fixedNow,
      )..saveGate = Completer<void>();
      final cubit = ReviewCubit(
        repository: repository,
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
      );
      addTearDown(cubit.close);

      await cubit.loadDueCards();
      cubit.revealAnswer();

      // Double tap: "Bom" and then "Fácil" before the first write finishes.
      final first = cubit.rateCurrentCard(ReviewRating.good);
      final second = cubit.rateCurrentCard(ReviewRating.easy);
      repository.saveGate!.complete();
      await Future.wait([first, second]);

      expect(await repository.getReviewTimestamps(), hasLength(1));
      final saved = (await repository.getAllCards()).single;
      expect(saved.intervalDays, 1); // "good" on a new card, not "easy" (4).
      expect(
        cubit.state,
        const ReviewCompleted(
          reviewedCount: 1,
          canUndo: true,
          correctCount: 1,
          againCount: 0,
          streakDays: 1,
          reviewedToday: 1,
        ),
      );
    });

    test(
      'undoLastRating returns false when the undo cannot be saved',
      () async {
        final repository = _ControllableRepository(
          seed: [sampleCards.first],
          clock: () => fixedNow,
        );
        final cubit = ReviewCubit(
          repository: repository,
          scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
        );
        addTearDown(cubit.close);

        await cubit.loadDueCards();
        cubit.revealAnswer();
        await cubit.rateCurrentCard(ReviewRating.good);

        repository.failSaves = true;
        expect(await cubit.undoLastRating(), isFalse);
        expect(
          cubit.state,
          const ReviewCompleted(
            reviewedCount: 1,
            canUndo: true,
            correctCount: 1,
            againCount: 0,
            streakDays: 1,
            reviewedToday: 1,
          ),
        );

        repository.failSaves = false;
        expect(await cubit.undoLastRating(), isTrue);
        expect(cubit.state, isA<ReviewInProgress>());
      },
    );
  });

  group('refreshDueCards', () {
    final now = DateTime(2026, 12, 2, 10);

    test(
      'stays on the empty screen (no loading) when nothing is due',
      () async {
        final repository = InMemoryFlashcardRepository(
          seed: [],
          clock: () => now,
        );
        final cubit = ReviewCubit(repository: repository);
        await cubit.loadDueCards();
        final states = <ReviewState>[];
        final sub = cubit.stream.listen(states.add);

        expect(await cubit.refreshDueCards(), isFalse);
        await pumpEventQueue();

        expect(states, isEmpty);
        expect(cubit.state, isA<ReviewEmpty>());
        await sub.cancel();
        await cubit.close();
      },
    );

    test('starts the session when a card became due', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [],
        clock: () => now,
      );
      final cubit = ReviewCubit(repository: repository);
      await cubit.loadDueCards();
      expect(cubit.state, isA<ReviewEmpty>());

      await repository.saveCard(
        Flashcard(
          id: 'a',
          front: 'Hello',
          back: 'Olá',
          nextReviewAt: now.subtract(const Duration(minutes: 1)),
        ),
      );

      expect(await cubit.refreshDueCards(), isTrue);
      expect(cubit.state, isA<ReviewInProgress>());
      await cubit.close();
    });
  });

  test('undo restores the session counters too', () async {
    final now = DateTime(2026, 12, 2, 10);
    final repository = InMemoryFlashcardRepository(
      seed: [
        for (final id in ['a', 'b', 'c'])
          Flashcard(id: id, front: id, back: id, nextReviewAt: now),
      ],
      clock: () => now,
    );
    final cubit = ReviewCubit(
      repository: repository,
      scheduler: SpacedRepetitionScheduler(clock: () => now),
    );
    addTearDown(cubit.close);

    await cubit.loadDueCards();
    cubit.revealAnswer();
    await cubit.rateCurrentCard(ReviewRating.good);
    cubit.revealAnswer();
    await cubit.rateCurrentCard(ReviewRating.easy);

    var state = cubit.state as ReviewInProgress;
    expect((state.combo, state.correctCount), (2, 2));

    await cubit.undoLastRating();
    state = cubit.state as ReviewInProgress;
    expect(state.currentIndex, 1);
    expect(state.isAnswerVisible, isTrue);
    expect(
      (state.combo, state.correctCount, state.lastRating),
      (1, 1, ReviewRating.good),
    );
  });

  test('a miss resets the combo', () async {
    final now = DateTime(2026, 12, 2, 10);
    final repository = InMemoryFlashcardRepository(
      seed: [
        for (final id in ['a', 'b', 'c'])
          Flashcard(id: id, front: id, back: id, nextReviewAt: now),
      ],
      clock: () => now,
    );
    final cubit = ReviewCubit(
      repository: repository,
      scheduler: SpacedRepetitionScheduler(clock: () => now),
    );
    addTearDown(cubit.close);

    await cubit.loadDueCards();
    cubit.revealAnswer();
    await cubit.rateCurrentCard(ReviewRating.good);
    cubit.revealAnswer();
    await cubit.rateCurrentCard(ReviewRating.again);

    final state = cubit.state as ReviewInProgress;
    expect(state.combo, 0);
    expect((state.correctCount, state.againCount), (1, 1));
    expect(state.lastRating, ReviewRating.again);
  });

  group('ReviewCubit daily goal', () {
    final manyCards = [
      for (var i = 0; i < 7; i++)
        Flashcard(
          id: 'g$i',
          front: 'Phrase $i',
          back: 'Frase $i',
          nextReviewAt: fixedNow,
        ),
    ];

    test('a session takes only what is missing to reach the goal', () async {
      final repository = InMemoryFlashcardRepository(
        seed: manyCards,
        clock: () => fixedNow,
      );
      await repository.recordReview(
        cardId: 'other',
        rating: ReviewRating.good,
        reviewedAt: fixedNow,
      );
      final cubit = ReviewCubit(
        repository: repository,
        scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
        dailyGoal: () => 5,
      );

      await cubit.loadDueCards();

      expect((cubit.state as ReviewInProgress).totalCards, 4);
      await cubit.close();
    });

    test(
      'goal met: empty with pending cards, extra round loads a batch',
      () async {
        final repository = InMemoryFlashcardRepository(
          seed: manyCards,
          clock: () => fixedNow,
        );
        for (var i = 0; i < 5; i++) {
          await repository.recordReview(
            cardId: 'other',
            rating: ReviewRating.good,
            reviewedAt: fixedNow,
          );
        }
        final cubit = ReviewCubit(
          repository: repository,
          scheduler: SpacedRepetitionScheduler(clock: () => fixedNow),
          dailyGoal: () => 5,
        );

        await cubit.loadDueCards();
        // No future card: nothing to count down to (no reload loop).
        expect(cubit.state, const ReviewEmpty(pendingBeyondGoal: 7));

        await cubit.loadDueCards(extra: true);
        expect((cubit.state as ReviewInProgress).totalCards, 5);
        await cubit.close();
      },
    );
  });
}
