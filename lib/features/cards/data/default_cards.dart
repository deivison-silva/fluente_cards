import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

/// Starter deck seeded on first launch (in-memory repo and SQLite).
/// Real-world workplace phrases in English with Portuguese translations.
List<Flashcard> defaultCards(DateTime now) {
  return [
    Flashcard(
      id: '1',
      front: 'I need to follow through on this task before Friday.',
      back: 'Preciso levar essa tarefa até o fim antes de sexta-feira.',
      tag: 'Trabalho',
      nextReviewAt: now,
    ),
    Flashcard(
      id: '2',
      front: 'We ran into a crash in production right after the release.',
      back: 'Encontramos um crash em produção logo após o lançamento.',
      tag: 'Tech',
      nextReviewAt: now,
    ),
    Flashcard(
      id: '3',
      front: 'Could you walk me through how this endpoint works?',
      back:
          'Você poderia me explicar passo a passo como esse endpoint funciona?',
      tag: 'Reunião',
      nextReviewAt: now,
    ),
  ];
}
