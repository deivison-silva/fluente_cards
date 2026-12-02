# Etapa 2 — Camada de Domínio (Dart Puro)

A camada de domínio **não importa `package:flutter/...`**. Ela contém apenas regras de negócio puras, imutáveis e 100% determinísticas — o que a torna trivial de testar e independente de UI ou banco de dados.

---

## 1. Entidade `Flashcard`

**Arquivo:** `lib/features/cards/domain/entities/flashcard.dart`

### Responsabilidades
- Representar um card de revisão com frente (`front`), verso (`back`), tag opcional (`tag`) e metadados do algoritmo SM-2 (`repetitions`, `intervalDays`, `easeFactor`, `nextReviewAt`).
- Expor `isDueAt(DateTime reference)` para verificar se o card já venceu em uma data de referência.
- Ser imutável (`copyWith`) e comparável por valor (`Equatable`).

```dart
import 'package:equatable/equatable.dart';

class Flashcard extends Equatable {
  const Flashcard({
    required this.id,
    required this.front,
    required this.back,
    required this.nextReviewAt,
    this.tag,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.easeFactor = 2.5,
  });

  final String id;
  final String front;
  final String back;
  final String? tag;
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final DateTime nextReviewAt;

  bool isDueAt(DateTime reference) => !nextReviewAt.isAfter(reference);

  Flashcard copyWith({
    String? id,
    String? front,
    String? back,
    String? tag,
    int? repetitions,
    int? intervalDays,
    double? easeFactor,
    DateTime? nextReviewAt,
  }) {
    return Flashcard(
      id: id ?? this.id,
      front: front ?? this.front,
      back: back ?? this.back,
      tag: tag ?? this.tag,
      repetitions: repetitions ?? this.repetitions,
      intervalDays: intervalDays ?? this.intervalDays,
      easeFactor: easeFactor ?? this.easeFactor,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    front,
    back,
    tag,
    repetitions,
    intervalDays,
    easeFactor,
    nextReviewAt,
  ];
}
```

---

## 2. Contrato `FlashcardRepository`

**Arquivo:** `lib/features/cards/domain/repositories/flashcard_repository.dart`

### Por que `abstract interface class`?
No Dart 3, `abstract interface class` deixa explícito que esse tipo existe apenas como **contrato** (não pode ser herdado com `extends` fora da biblioteca, apenas implementado com `implements`).

Na Semana 1 vamos implementar esse contrato em memória; na Semana 2 vamos trocá-lo por **Drift (SQLite)** sem alterar nenhuma linha do domínio, do `ReviewCubit` ou da `ReviewPage`.

```dart
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

abstract interface class FlashcardRepository {
  Future<List<Flashcard>> getDueCards({DateTime? reference});

  Future<List<Flashcard>> getAllCards();

  Future<void> saveCard(Flashcard card);

  Future<void> deleteCard(String id);
}
```

---

## 3. Algoritmo SM-2 Simplificado (`SpacedRepetitionScheduler`)

**Arquivo:** `lib/features/cards/domain/spaced_repetition.dart`

### Regras de negócio implementadas
- **`ReviewRating.again` (Errei):**
  - Zera `repetitions` para `0`;
  - Define `intervalDays` para `1` dia;
  - Reduz `easeFactor` em `0.2`, respeitando o piso `minEaseFactor = 1.3`.
- **`ReviewRating.good` (Bom) / `ReviewRating.easy` (Fácil):**
  - Incrementa `repetitions` em `+1`;
  - Se `easy`, soma `+0.15` no `easeFactor` (com teto de `5.0`); se `good`, mantém o `easeFactor`;
  - **1ª repetição:** `1` dia (`good`) ou `4` dias (`easy`);
  - **2ª repetição:** `6` dias (`good`) ou `7` dias (`easy`);
  - **3ª+ repetição:** `intervalDays * easeFactor` (ou `* easeFactor * 1.3` se `easy`), arredondado e limitado entre `1` e `3650` dias.

### Decisão técnica importante: `clock` injetável
Em vez de chamar `DateTime.now()` diretamente dentro de `schedule(...)`, a classe recebe `this.clock = _defaultClock`. Nos testes unitários, passamos `clock: () => fixedNow` — garantindo testes 100% determinísticos que nunca falham por diferença de milissegundos ou fuso horário.

```dart
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

enum ReviewRating { again, good, easy }

/// Simplified SM-2 spaced-repetition scheduler.
///
/// Kept as pure Dart with an injectable clock so scheduling rules remain
/// deterministic and fast to unit test.
class SpacedRepetitionScheduler {
  const SpacedRepetitionScheduler({this.clock = _defaultClock});

  static const double minEaseFactor = 1.3;

  final DateTime Function() clock;

  static DateTime _defaultClock() => DateTime.now();

  Flashcard schedule(Flashcard card, ReviewRating rating) {
    final now = clock();

    if (rating == ReviewRating.again) {
      final nextEase = (card.easeFactor - 0.2).clamp(minEaseFactor, 5.0);
      return card.copyWith(
        repetitions: 0,
        intervalDays: 1,
        easeFactor: nextEase,
        nextReviewAt: now.add(const Duration(days: 1)),
      );
    }

    final nextRepetitions = card.repetitions + 1;
    final easeDelta = rating == ReviewRating.easy ? 0.15 : 0.0;
    final nextEase = (card.easeFactor + easeDelta).clamp(minEaseFactor, 5.0);

    final int nextInterval;
    if (nextRepetitions == 1) {
      nextInterval = rating == ReviewRating.easy ? 4 : 1;
    } else if (nextRepetitions == 2) {
      nextInterval = rating == ReviewRating.easy ? 7 : 6;
    } else {
      final multiplier = rating == ReviewRating.easy
          ? nextEase * 1.3
          : nextEase;
      nextInterval = (card.intervalDays * multiplier).round().clamp(1, 3650);
    }

    return card.copyWith(
      repetitions: nextRepetitions,
      intervalDays: nextInterval,
      easeFactor: nextEase,
      nextReviewAt: now.add(Duration(days: nextInterval)),
    );
  }
}
```

---

## Checklist da Etapa 2

- [ ] `lib/features/cards/domain/entities/flashcard.dart` criado
- [ ] `lib/features/cards/domain/repositories/flashcard_repository.dart` criado
- [ ] `lib/features/cards/domain/spaced_repetition.dart` criado

---

## Conteúdos Complementares

- [Algoritmo SM-2 Original (SuperMemo / Piotr Wozniak)](https://super-memory.com/english/ol/sm2.htm) — especificação original do algoritmo de repetição espaçada que inspirou o Anki e este projeto.
- [Dart 3 — `abstract interface class` e Class Modifiers](https://dart.dev/language/class-modifiers) — quando usar `interface`, `abstract interface`, `base` e `final`.
- [Pacote `equatable` — Por que igualdade por valor importa](https://pub.dev/packages/equatable) — como `props` evita bugs de comparação em estados e entidades imutáveis.
- [Flutter Architecture — Domain & Repository Pattern](https://docs.flutter.dev/app-architecture/guide#data-layer) — papel dos repositórios como fronteira de abstração.

**Próxima etapa:** [03-camada-de-dados.md](03-camada-de-dados.md)
