# Etapa 3 — Camada de Dados (Repositório em Memória)

Na Semana 1 usamos uma implementação em memória (`InMemoryFlashcardRepository`) para validar rapidamente o fluxo do `Cubit`, a UI e os testes, sem adicionar a complexidade de geração de código do Drift antes da hora.

Além de acelerar a Semana 1, esse repositório continua útil nos testes unitários e widget tests mesmo depois que o Drift entrar na Semana 2.

---

## Implementação `InMemoryFlashcardRepository`

**Arquivo:** `lib/features/cards/data/in_memory_flashcard_repository.dart`

### Pontos de atenção
- Aceita `seed` e `clock` opcionais no construtor — isso facilita criar cenários controlados nos testes (lista vazia, 1 card, 2 cards, data fixa).
- Quando `seed` não é informado, carrega 3 frases reais de inglês voltadas para o dia a dia de trabalho/tech (`Trabalho`, `Tech`, `Reunião`).
- `getDueCards` filtra usando `card.isDueAt(now)` e retorna uma lista não expansível (`growable: false`).
- `saveCard` faz *upsert* (insere se não existir, substitui se o `id` já existir).

```dart
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';

/// Temporary in-memory repository used in Week 1 to validate Cubit/UI flows.
/// Replaced by a Drift (SQLite) implementation in Week 2 without changing
/// any domain or presentation code.
class InMemoryFlashcardRepository implements FlashcardRepository {
  InMemoryFlashcardRepository({
    List<Flashcard>? seed,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _cards = List<Flashcard>.from(
         seed ?? _defaultSeed(clock ?? DateTime.now),
       );

  final DateTime Function() _clock;
  final List<Flashcard> _cards;

  static List<Flashcard> _defaultSeed(DateTime Function() clock) {
    final now = clock();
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
        back: 'Você poderia me explicar passo a passo como esse endpoint funciona?',
        tag: 'Reunião',
        nextReviewAt: now,
      ),
    ];
  }

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) async {
    final now = reference ?? _clock();
    return _cards.where((card) => card.isDueAt(now)).toList(growable: false);
  }

  @override
  Future<List<Flashcard>> getAllCards() async {
    return List<Flashcard>.unmodifiable(_cards);
  }

  @override
  Future<void> saveCard(Flashcard card) async {
    final index = _cards.indexWhere((item) => item.id == card.id);
    if (index == -1) {
      _cards.add(card);
    } else {
      _cards[index] = card;
    }
  }

  @override
  Future<void> deleteCard(String id) async {
    _cards.removeWhere((card) => card.id == id);
  }
}
```

---

## Checklist da Etapa 3

- [ ] `lib/features/cards/data/in_memory_flashcard_repository.dart` criado

---

## Conteúdos Complementares

- [Flutter Architecture — Offline-First Support](https://docs.flutter.dev/app-architecture/design-patterns/offline-first) — padrão oficial de persistência local e desacoplamento via repositório.
- [Drift (SQLite para Flutter/Dart) — Getting Started](https://drift.simonbinder.eu/docs/getting-started/) — leitura recomendada já visando a **Semana 2**, quando o `InMemoryFlashcardRepository` será substituído por SQLite real.
- [BLoC Library — Architecture (Data Layer)](https://bloclibrary.dev/architecture/#data-layer) — como a camada de dados se conecta ao `RepositoryProvider`.

**Próxima etapa:** [04-estado-com-cubit.md](04-estado-com-cubit.md)
