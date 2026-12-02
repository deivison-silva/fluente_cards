# Etapa 4 — Gerenciamento de Estado com `Cubit` e `sealed class`

Esta é a etapa principal para aprender `flutter_bloc` (`Cubit`) com padrão de produção: **estados explícitos e mutuamente exclusivos** em vez de um único objeto cheio de booleans (`isLoading`, `hasError`, `isEmpty`, `isCompleted`).

---

## 1. Modelagem de Estados (`ReviewState`)

**Arquivo:** `lib/features/review/presentation/cubit/review_state.dart`

### Por que `sealed class` (Dart 3)?
Com `sealed class ReviewState`, todas as subclasses possíveis são conhecidas em tempo de compilação:
1. `ReviewLoading` — buscando cards pendentes;
2. `ReviewEmpty` — não há cards vencidos para hoje;
3. `ReviewInProgress` — sessão ativa com fila (`queue`), índice atual (`currentIndex`) e controle de revelação (`isAnswerVisible`);
4. `ReviewCompleted` — todos os cards da fila foram avaliados (`reviewedCount`);
5. `ReviewFailure` — erro ao carregar ou salvar (`message`).

Na UI, um `switch (state)` se torna **exaustivo**: se você adicionar um novo estado no futuro e esquecer de tratá-lo na tela, o compilador acusa erro na hora.

```dart
import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

sealed class ReviewState extends Equatable {
  const ReviewState();

  @override
  List<Object?> get props => [];
}

final class ReviewLoading extends ReviewState {
  const ReviewLoading();
}

final class ReviewEmpty extends ReviewState {
  const ReviewEmpty();
}

final class ReviewInProgress extends ReviewState {
  const ReviewInProgress({
    required this.queue,
    required this.currentIndex,
    required this.isAnswerVisible,
  });

  final List<Flashcard> queue;
  final int currentIndex;
  final bool isAnswerVisible;

  Flashcard get currentCard => queue[currentIndex];
  int get totalCards => queue.length;
  int get reviewedCount => currentIndex;

  ReviewInProgress copyWith({
    List<Flashcard>? queue,
    int? currentIndex,
    bool? isAnswerVisible,
  }) {
    return ReviewInProgress(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isAnswerVisible: isAnswerVisible ?? this.isAnswerVisible,
    );
  }

  @override
  List<Object?> get props => [queue, currentIndex, isAnswerVisible];
}

final class ReviewCompleted extends ReviewState {
  const ReviewCompleted({required this.reviewedCount});

  final int reviewedCount;

  @override
  List<Object?> get props => [reviewedCount];
}

final class ReviewFailure extends ReviewState {
  const ReviewFailure({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
```

---

## 2. Lógica de Sessão (`ReviewCubit`)

**Arquivo:** `lib/features/review/presentation/cubit/review_cubit.dart`

### Fluxo do `Cubit`
Cada ação do usuário chama um método público, que executa a regra e chama `emit(novoEstado)`:
- `loadDueCards()` → emite `ReviewLoading`, consulta `_repository.getDueCards()` e emite `ReviewEmpty`, `ReviewInProgress` ou `ReviewFailure`.
- `revealAnswer()` → só age se o estado atual for `ReviewInProgress` e a resposta ainda não estiver visível.
- `rateCurrentCard(ReviewRating rating)` → trava de segurança: **ignora avaliações antes de a resposta ser revelada** (`if (current is! ReviewInProgress || !current.isAnswerVisible) return;`). Caso contrário, calcula o próximo agendamento no `_scheduler`, salva no `_repository` e avança o índice (ou emite `ReviewCompleted` ao terminar a fila).

### Nota importante sobre Dart 3.13 (`prefer_initializing_formals`)
No **Dart 3.13+**, o linter `flutter_lints` (`prefer_initializing_formals`) recomenda usar **private named parameters** (`required this._repository` e `this._scheduler`) no construtor — o nome público do parâmetro continua sendo `repository` e `scheduler` para quem chama `ReviewCubit(repository: ...)`.

> **Se você estiver em uma versão do Dart anterior à 3.13**, substitua o construtor por:
> ```dart
> ReviewCubit({
>   required FlashcardRepository repository,
>   SpacedRepetitionScheduler scheduler = const SpacedRepetitionScheduler(),
> }) : _repository = repository,
>      _scheduler = scheduler,
>      super(const ReviewLoading());
> ```

### Código completo (`review_cubit.dart`)

```dart
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit({
    required this._repository,
    this._scheduler = const SpacedRepetitionScheduler(),
  }) : super(const ReviewLoading());

  final FlashcardRepository _repository;
  final SpacedRepetitionScheduler _scheduler;

  Future<void> loadDueCards() async {
    emit(const ReviewLoading());
    try {
      final dueCards = await _repository.getDueCards();
      if (dueCards.isEmpty) {
        emit(const ReviewEmpty());
        return;
      }
      emit(
        ReviewInProgress(
          queue: dueCards,
          currentIndex: 0,
          isAnswerVisible: false,
        ),
      );
    } catch (_) {
      emit(
        const ReviewFailure(
          message: 'Não foi possível carregar os cards de revisão.',
        ),
      );
    }
  }

  void revealAnswer() {
    final current = state;
    if (current is! ReviewInProgress || current.isAnswerVisible) return;
    emit(current.copyWith(isAnswerVisible: true));
  }

  Future<void> rateCurrentCard(ReviewRating rating) async {
    final current = state;
    if (current is! ReviewInProgress || !current.isAnswerVisible) return;

    try {
      final updatedCard = _scheduler.schedule(current.currentCard, rating);
      await _repository.saveCard(updatedCard);

      final nextIndex = current.currentIndex + 1;
      if (nextIndex >= current.totalCards) {
        emit(ReviewCompleted(reviewedCount: current.totalCards));
        return;
      }

      emit(current.copyWith(currentIndex: nextIndex, isAnswerVisible: false));
    } catch (_) {
      emit(
        const ReviewFailure(
          message: 'Erro ao salvar sua avaliação. Tente novamente.',
        ),
      );
    }
  }
}
```

---

## Checklist da Etapa 4

- [ ] `lib/features/review/presentation/cubit/review_state.dart` criado
- [ ] `lib/features/review/presentation/cubit/review_cubit.dart` criado

---

## Conteúdos Complementares

- [BLoC Library — Core Concepts (`Cubit` vs `Bloc`)](https://bloclibrary.dev/bloc-concepts/) — guia oficial explicando quando escolher `Cubit` e como funciona o fluxo de `emit`.
- [Dart 3 — `sealed` Classes e Exhaustiveness Checking](https://dart.dev/language/class-modifiers#sealed) — por que `sealed class` elimina estados impossíveis em tempo de compilação.
- [Dart Linter — `prefer_initializing_formals`](https://dart.dev/tools/linter-rules/prefer_initializing_formals) — explicação oficial da regra de lint que motivou o uso de `required this._repository` no Dart 3.13.
- [BLoC Library — Architecture](https://bloclibrary.dev/architecture/) — boas práticas de separação entre camada de estado e camada de domínio/dados.

**Próxima etapa:** [05-interface-e-composicao.md](05-interface-e-composicao.md)
