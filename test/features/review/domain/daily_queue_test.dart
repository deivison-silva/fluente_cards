import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/review/domain/daily_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 3, 9);

  Flashcard card(String id, {int lapses = 0}) => Flashcard(
    id: id,
    front: 'front $id',
    back: 'back $id',
    nextReviewAt: now,
    lapses: lapses,
  );

  final due = [for (var i = 0; i < 8; i++) card('$i')];

  test('caps the queue at what is missing to reach the goal', () {
    expect(planDailyQueue(due: due, goal: 5, reviewedToday: 0), hasLength(5));
    expect(planDailyQueue(due: due, goal: 5, reviewedToday: 3), hasLength(2));
    expect(planDailyQueue(due: due, goal: 5, reviewedToday: 9), isEmpty);
  });

  test('learning-step cards always come along, first', () {
    final queue = planDailyQueue(
      due: [...due, card('learning', lapses: 1)],
      goal: 5,
      reviewedToday: 5,
    );
    expect(queue.map((c) => c.id), ['learning']);
  });

  test('an extra round takes a fresh goal-sized batch', () {
    expect(
      planDailyQueue(due: due, goal: 5, reviewedToday: 9, extra: true),
      hasLength(5),
    );
  });

  test('summary matches the planned queue', () {
    final summary = DailyQueueSummary.of(
      learningDue: 1,
      otherDue: 8,
      goal: 5,
      reviewedToday: 2,
    );
    expect(summary.today, 4);
    expect(summary.beyondGoal, 5);
  });

  group('new cards fill the goal', () {
    Flashcard upcoming(String id, {int days = 1}) => Flashcard(
      id: id,
      front: 'front $id',
      back: 'back $id',
      nextReviewAt: now.add(Duration(days: days)),
    );

    final later = [for (var i = 0; i < 8; i++) upcoming('n$i')];

    test('when the due cards fall short of the goal', () {
      final queue = planDailyQueue(
        due: due.take(5).toList(),
        goal: 10,
        reviewedToday: 0,
        upcoming: later,
      );
      expect(queue, hasLength(10));
      // Due cards first; the new ones only complete the goal.
      expect(queue.take(5), due.take(5));
      expect(queue.skip(5).map((c) => c.id), ['n0', 'n1', 'n2', 'n3', 'n4']);
    });

    test('never past the goal, nor once it is met', () {
      expect(
        planDailyQueue(due: due, goal: 5, reviewedToday: 0, upcoming: later),
        due.take(5),
      );
      expect(
        planDailyQueue(due: [], goal: 10, reviewedToday: 10, upcoming: later),
        isEmpty,
      );
    });

    test('not in an extra round', () {
      expect(
        planDailyQueue(
          due: due.take(2).toList(),
          goal: 10,
          reviewedToday: 10,
          extra: true,
          upcoming: later,
        ),
        due.take(2),
      );
    });

    test('the summary counts them', () {
      final summary = DailyQueueSummary.of(
        learningDue: 0,
        otherDue: 5,
        goal: 10,
        reviewedToday: 0,
        upcomingNew: 75,
      );
      expect(summary.today, 10);
      expect(summary.beyondGoal, 0);
    });

    test('only never-reviewed cards that are not due, in release order', () {
      final cards = [
        upcoming('10', days: 1),
        upcoming('9', days: 1),
        upcoming('20', days: 2),
        card('due'),
        upcoming('reviewed'),
        // Reset by a lapse, but it has history.
        upcoming('lapsed'),
        // Imported with progress, without history.
        upcoming('imported').copyWith(repetitions: 2),
      ];
      final result = upcomingNewCards(
        cards: cards,
        reviewedIds: {'reviewed', 'lapsed'},
        now: now,
      );
      expect(result.map((c) => c.id), ['9', '10', '20']);
    });
  });
}
