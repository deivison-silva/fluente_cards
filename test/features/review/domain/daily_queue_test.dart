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
}
