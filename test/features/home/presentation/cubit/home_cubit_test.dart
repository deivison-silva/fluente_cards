import 'package:bloc_test/bloc_test.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_cubit.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingHomeRepository implements FlashcardRepository {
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

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  group('HomeCubit', () {
    blocTest<HomeCubit, HomeState>(
      'emits [HomeLoading, HomeFailure] when repository throws',
      build: () => HomeCubit(repository: _FailingHomeRepository()),
      act: (cubit) => cubit.loadSummary(),
      expect: () => [
        const HomeLoading(),
        const HomeFailure(
          message: 'Não foi possível carregar o resumo diário.',
        ),
      ],
    );

    blocTest<HomeCubit, HomeState>(
      'computes due count, up-to-date count, next scheduled date, and dueByTag',
      build: () {
        final repository = InMemoryFlashcardRepository(
          seed: [
            Flashcard(
              id: '1',
              front: 'a',
              back: 'a',
              tag: 'Trabalho',
              nextReviewAt: fixedNow.subtract(const Duration(hours: 2)),
            ),
            Flashcard(
              id: '2',
              front: 'b',
              back: 'b',
              tag: 'Tech',
              nextReviewAt: fixedNow,
            ),
            Flashcard(
              id: '3',
              front: 'c',
              back: 'c',
              tag: 'Tech',
              nextReviewAt: fixedNow.subtract(const Duration(minutes: 5)),
            ),
            Flashcard(
              id: '4',
              front: 'd',
              back: 'd',
              tag: 'Reunião',
              repetitions: 1,
              nextReviewAt: fixedNow.add(const Duration(days: 3)),
            ),
            Flashcard(
              id: '5',
              front: 'e',
              back: 'e',
              tag: 'Reunião',
              repetitions: 1,
              nextReviewAt: fixedNow.add(const Duration(days: 1)),
            ),
          ],
          clock: () => fixedNow,
        );
        return HomeCubit(repository: repository, clock: () => fixedNow);
      },
      act: (cubit) => cubit.loadSummary(),
      expect: () => [
        const HomeLoading(),
        HomeLoaded(
          dueCount: 3,
          totalCount: 5,
          upToDateCount: 2,
          dueByTag: const {'Tech': 2, 'Trabalho': 1},
          nextScheduledReviewAt: fixedNow.add(const Duration(days: 1)),
        ),
      ],
    );

    blocTest<HomeCubit, HomeState>(
      'computes reviewedTodayCount and consecutive day streak',
      build: () {
        final repository = InMemoryFlashcardRepository(
          seed: [],
          reviewTimestamps: [
            fixedNow.subtract(const Duration(minutes: 10)),
            fixedNow.subtract(const Duration(hours: 2)),
            fixedNow.subtract(const Duration(days: 1)),
            fixedNow.subtract(const Duration(days: 2)),
            // Gap on day -3, so day -4 must not extend the current streak.
            fixedNow.subtract(const Duration(days: 4)),
          ],
          clock: () => fixedNow,
        );
        return HomeCubit(repository: repository, clock: () => fixedNow);
      },
      act: (cubit) => cubit.loadSummary(),
      expect: () => const [
        HomeLoading(),
        HomeLoaded(
          dueCount: 0,
          totalCount: 0,
          upToDateCount: 0,
          dueByTag: {},
          reviewedTodayCount: 2,
          currentStreakDays: 3,
        ),
      ],
    );

    blocTest<HomeCubit, HomeState>(
      'keeps the streak across a daylight-saving change',
      build: () {
        // 2026-03-08 is 23 h long in time zones that follow US DST rules;
        // stepping back 24 h from 03-09 00:00 would skip that day.
        final now = DateTime(2026, 3, 9, 12);
        final repository = InMemoryFlashcardRepository(
          seed: [],
          reviewTimestamps: [
            DateTime(2026, 3, 9, 9),
            DateTime(2026, 3, 8, 9),
            DateTime(2026, 3, 7, 9),
          ],
          clock: () => now,
        );
        return HomeCubit(repository: repository, clock: () => now);
      },
      act: (cubit) => cubit.loadSummary(),
      expect: () => const [
        HomeLoading(),
        HomeLoaded(
          dueCount: 0,
          totalCount: 0,
          upToDateCount: 0,
          dueByTag: {},
          reviewedTodayCount: 1,
          currentStreakDays: 3,
        ),
      ],
    );
  });
}
