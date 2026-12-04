import 'dart:math' as math;

import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

/// Picks which due cards make up today's session, honouring the daily goal.
///
/// Cards in an intraday learning step (missed minutes ago, `lapses > 0`)
/// always come along: holding them back would break the 10 min / 1 h steps.
/// The remaining due cards are capped at what is still missing to reach
/// [goal] today. With [extra] the cap is a fresh [goal]-sized round, for
/// when the goal is already met but the user wants to keep going.
///
/// When the due cards don't reach the goal, [upcoming] new cards (see
/// [upcomingNewCards]) come forward to fill it: the starter deck releases a
/// few phrases a day, and a goal larger than that could never be met. An
/// [extra] round only takes due cards, so the deck is not rushed through.
List<Flashcard> planDailyQueue({
  required List<Flashcard> due,
  required int goal,
  required int reviewedToday,
  bool extra = false,
  List<Flashcard> upcoming = const [],
}) {
  final learning = <Flashcard>[];
  final others = <Flashcard>[];
  for (final card in due) {
    (card.lapses > 0 ? learning : others).add(card);
  }
  final room = extra ? goal : (goal - reviewedToday).clamp(0, goal);
  final picked = others.take(room).toList();
  final fill = extra ? 0 : room - picked.length;
  return [...learning, ...picked, ...upcoming.take(fill)];
}

/// Cards never reviewed and not due yet, in release order: the starter
/// deck's later batches. [reviewedIds] are the cards with a review in the
/// history: the card's own fields are not enough, since a lapsed card is
/// reset to zero repetitions too. Both must say "new", so a card imported
/// with progress but without history is not taken for one.
List<Flashcard> upcomingNewCards({
  required Iterable<Flashcard> cards,
  required Set<String> reviewedIds,
  required DateTime now,
}) {
  final upcoming = [
    for (final card in cards)
      if (!card.isDueAt(now) &&
          card.repetitions == 0 &&
          card.lapses == 0 &&
          !reviewedIds.contains(card.id))
        card,
  ];
  return upcoming..sort(_releaseOrder);
}

/// By release date, then by deck position (starter ids are positions).
int _releaseOrder(Flashcard a, Flashcard b) {
  final byDate = a.nextReviewAt.compareTo(b.nextReviewAt);
  if (byDate != 0) return byDate;
  final ia = int.tryParse(a.id);
  final ib = int.tryParse(b.id);
  if (ia != null && ib != null) return ia.compareTo(ib);
  return a.id.compareTo(b.id);
}

/// Counts for the home screen, derived the same way as [planDailyQueue].
class DailyQueueSummary {
  const DailyQueueSummary({required this.today, required this.beyondGoal});

  factory DailyQueueSummary.of({
    required int learningDue,
    required int otherDue,
    required int goal,
    required int reviewedToday,
    int upcomingNew = 0,
  }) {
    final room = (goal - reviewedToday).clamp(0, goal);
    final others = otherDue < room ? otherDue : room;
    final early = math.min(upcomingNew, room - others);
    return DailyQueueSummary(
      today: learningDue + others + early,
      beyondGoal: otherDue - others,
    );
  }

  /// Cards the next session will show.
  final int today;

  /// Due cards held back because the daily goal is (or will be) met.
  final int beyondGoal;
}
