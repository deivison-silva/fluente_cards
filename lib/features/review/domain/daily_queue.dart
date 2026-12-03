import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

/// Picks which due cards make up today's session, honouring the daily goal.
///
/// Cards in an intraday learning step (missed minutes ago, `lapses > 0`)
/// always come along: holding them back would break the 10 min / 1 h steps.
/// The remaining due cards are capped at what is still missing to reach
/// [goal] today. With [extra] the cap is a fresh [goal]-sized round, for
/// when the goal is already met but the user wants to keep going.
List<Flashcard> planDailyQueue({
  required List<Flashcard> due,
  required int goal,
  required int reviewedToday,
  bool extra = false,
}) {
  final learning = <Flashcard>[];
  final others = <Flashcard>[];
  for (final card in due) {
    (card.lapses > 0 ? learning : others).add(card);
  }
  final room = extra ? goal : (goal - reviewedToday).clamp(0, goal);
  return [...learning, ...others.take(room)];
}

/// Counts for the home screen, derived the same way as [planDailyQueue].
class DailyQueueSummary {
  const DailyQueueSummary({required this.today, required this.beyondGoal});

  factory DailyQueueSummary.of({
    required int learningDue,
    required int otherDue,
    required int goal,
    required int reviewedToday,
  }) {
    final room = (goal - reviewedToday).clamp(0, goal);
    final others = otherDue < room ? otherDue : room;
    return DailyQueueSummary(
      today: learningDue + others,
      beyondGoal: otherDue - others,
    );
  }

  /// Cards the next session will show.
  final int today;

  /// Due cards held back because the daily goal is (or will be) met.
  final int beyondGoal;
}
