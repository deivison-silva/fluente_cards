import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/notifications/data/reminding_flashcard_repository.dart';
import 'package:fluent_cards/features/notifications/domain/reminder_scheduler.dart';
import 'package:fluent_cards/features/notifications/domain/review_notifier.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeNotifier extends NoopReviewNotifier {
  DateTime? scheduledAt;
  int? scheduledCount;
  int cancels = 0;
  bool permission = true;

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> schedule({required DateTime at, required int dueCount}) async {
    scheduledAt = at;
    scheduledCount = dueCount;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    scheduledAt = null;
    scheduledCount = null;
  }
}

void main() {
  final now = DateTime(2026, 12, 2, 10);

  Flashcard card(String id, DateTime due) =>
      Flashcard(id: id, front: id, back: id, nextReviewAt: due);

  test('schedules the next due card and cancels when disabled', () async {
    final repository = InMemoryFlashcardRepository(
      seed: [card('a', now.add(const Duration(minutes: 10)))],
      clock: () => now,
    );
    final notifier = FakeNotifier();
    final scheduler = ReminderScheduler(
      repository: repository,
      notifier: notifier,
      settings: const ProfileSettings(notificationsEnabled: true),
      clock: () => now,
    );

    await scheduler.reschedule();
    expect(notifier.scheduledAt, now.add(const Duration(minutes: 10)));
    expect(notifier.scheduledCount, 1);

    await scheduler.updateSettings(const ProfileSettings());
    expect(notifier.scheduledAt, isNull);
    expect(notifier.cancels, 1);
  });

  test(
    're-plans when the deck changes through the wrapped repository',
    () async {
      final inner = InMemoryFlashcardRepository(seed: [], clock: () => now);
      final notifier = FakeNotifier();
      final scheduler = ReminderScheduler(
        repository: inner,
        notifier: notifier,
        settings: const ProfileSettings(notificationsEnabled: true),
        clock: () => now,
      );
      final repository = RemindingFlashcardRepository(
        inner,
        scheduler,
        settleDelay: Duration.zero,
      );

      await repository.saveCard(card('a', now.add(const Duration(hours: 1))));
      await pumpEventQueue();

      expect(notifier.scheduledAt, now.add(const Duration(hours: 1)));

      await repository.deleteCard('a');
      await pumpEventQueue();
      expect(notifier.scheduledAt, isNull);
    },
  );

  test('a rating re-plans once, after the writes settle', () async {
    final inner = InMemoryFlashcardRepository(seed: [], clock: () => now);
    final notifier = CountingNotifier();
    final scheduler = ReminderScheduler(
      repository: inner,
      notifier: notifier,
      settings: const ProfileSettings(notificationsEnabled: true),
      clock: () => now,
    );
    final repository = RemindingFlashcardRepository(
      inner,
      scheduler,
      settleDelay: const Duration(milliseconds: 50),
    );

    await repository.saveCard(card('a', now.add(const Duration(hours: 1))));
    await repository.recordReview(cardId: 'a', rating: ReviewRating.good);
    await pumpEventQueue();
    expect(notifier.schedules, 0, reason: 'nothing runs mid-animation');

    await Future<void>.delayed(const Duration(milliseconds: 80));
    await pumpEventQueue();
    expect(notifier.schedules, 1);
    expect(notifier.scheduledAt, now.add(const Duration(hours: 1)));
  });

  test('flush re-plans a pending write right away', () async {
    final inner = InMemoryFlashcardRepository(seed: [], clock: () => now);
    final notifier = CountingNotifier();
    final scheduler = ReminderScheduler(
      repository: inner,
      notifier: notifier,
      settings: const ProfileSettings(notificationsEnabled: true),
      clock: () => now,
    );
    final repository = RemindingFlashcardRepository(
      inner,
      scheduler,
      settleDelay: const Duration(hours: 1),
    );

    await repository.saveCard(card('a', now.add(const Duration(hours: 1))));
    repository.flush();
    await pumpEventQueue();
    expect(notifier.schedules, 1);

    repository.flush();
    await pumpEventQueue();
    expect(notifier.schedules, 1, reason: 'nothing left to flush');
  });
}

class CountingNotifier extends FakeNotifier {
  int schedules = 0;

  @override
  Future<void> schedule({required DateTime at, required int dueCount}) {
    schedules++;
    return super.schedule(at: at, dueCount: dueCount);
  }
}
