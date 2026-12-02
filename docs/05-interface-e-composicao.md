# Etapa 5 — Interface (`ReviewPage`) e Composição do App

Agora conectamos o `ReviewCubit` à interface Flutter usando Material 3, `BlocBuilder` com pattern matching exaustivo e injeção de dependência limpa na raiz do app.

---

## 1. Tela de Revisão (`ReviewPage`)

**Arquivo:** `lib/features/review/presentation/pages/review_page.dart`

### Destaques de implementação
- `ReviewPage` é um `StatelessWidget` puro — zero `setState`.
- `BlocBuilder<ReviewCubit, ReviewState>` faz o `switch (state)` exaustivo em cima da `sealed class` e usa destructuring (`ReviewCompleted(:final reviewedCount)`, `ReviewFailure(:final message)`).
- As ações de UI disparam métodos do Cubit com `context.read<ReviewCubit>()`.
- Cada estado visual fica isolado em um widget privado pequeno (`_ReviewSessionView`, `_EmptyView`, `_CompletedView`, `_ErrorView`).

```dart
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_cubit.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fluent Cards'), centerTitle: false),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: BlocBuilder<ReviewCubit, ReviewState>(
            builder: (context, state) {
              return switch (state) {
                ReviewLoading() => const Center(
                  child: CircularProgressIndicator(),
                ),
                ReviewEmpty() => _EmptyView(
                  onRefresh: () => context.read<ReviewCubit>().loadDueCards(),
                ),
                ReviewCompleted(:final reviewedCount) => _CompletedView(
                  reviewedCount: reviewedCount,
                  onReload: () => context.read<ReviewCubit>().loadDueCards(),
                ),
                ReviewFailure(:final message) => _ErrorView(
                  message: message,
                  onRetry: () => context.read<ReviewCubit>().loadDueCards(),
                ),
                ReviewInProgress() => _ReviewSessionView(state: state),
              };
            },
          ),
        ),
      ),
    );
  }
}

class _ReviewSessionView extends StatelessWidget {
  const _ReviewSessionView({required this.state});

  final ReviewInProgress state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = state.currentCard;
    final progress = (state.currentIndex + 1) / state.totalCards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Card ${state.currentIndex + 1} de ${state.totalCards}',
              style: theme.textTheme.labelLarge,
            ),
            if (card.tag != null)
              Chip(
                label: Text(card.tag!),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: progress),
        const SizedBox(height: 24),
        Expanded(
          child: Card(
            elevation: 0,
            color: theme.colorScheme.surfaceContainerHighest,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: state.isAnswerVisible
                  ? null
                  : () => context.read<ReviewCubit>().revealAnswer(),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      card.front,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    if (state.isAnswerVisible) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Divider(),
                      ),
                      Text(
                        card.back,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 24),
                      Text(
                        'Toque para ver a tradução',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (!state.isAnswerVisible)
          FilledButton(
            onPressed: () => context.read<ReviewCubit>().revealAnswer(),
            child: const Text('Mostrar resposta'),
          )
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.read<ReviewCubit>().rateCurrentCard(
                    ReviewRating.again,
                  ),
                  child: const Text('Errei'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => context.read<ReviewCubit>().rateCurrentCard(
                    ReviewRating.good,
                  ),
                  child: const Text('Bom'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => context.read<ReviewCubit>().rateCurrentCard(
                    ReviewRating.easy,
                  ),
                  child: const Text('Fácil'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline, size: 56),
          const SizedBox(height: 16),
          const Text(
            'Nenhum card pendente para hoje.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRefresh, child: const Text('Atualizar')),
        ],
      ),
    );
  }
}

class _CompletedView extends StatelessWidget {
  const _CompletedView({required this.reviewedCount, required this.onReload});

  final int reviewedCount;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.emoji_events_outlined, size: 56),
          const SizedBox(height: 16),
          Text(
            'Sessão concluída! $reviewedCount cards revisados.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onReload,
            child: const Text('Verificar novos cards'),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 56),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onRetry,
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }
}
```

---

## 2. Raiz do App (`FluentCardsApp`)

**Arquivo:** `lib/app/app.dart`

### Por que `repository` é um parâmetro opcional?
Permitir `FluentCardsApp(repository: ...)` deixa o widget test injetar um `InMemoryFlashcardRepository` com dados controlados, sem precisar de *service locator* global (`GetIt`) nem mocks complexos.

```dart
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_cubit.dart';
import 'package:fluent_cards/features/review/presentation/pages/review_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class FluentCardsApp extends StatelessWidget {
  const FluentCardsApp({super.key, this.repository});

  final FlashcardRepository? repository;

  @override
  Widget build(BuildContext context) {
    final resolvedRepository = repository ?? InMemoryFlashcardRepository();

    return RepositoryProvider<FlashcardRepository>.value(
      value: resolvedRepository,
      child: MaterialApp(
        title: 'Fluent Cards',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
        ),
        home: BlocProvider(
          create: (context) =>
              ReviewCubit(repository: context.read<FlashcardRepository>())
                ..loadDueCards(),
          child: const ReviewPage(),
        ),
      ),
    );
  }
}
```

---

## 3. Ponto de Entrada (`main.dart`)

**Arquivo:** `lib/main.dart`

Substitua todo o conteúdo gerado pelo `flutter create` por:

```dart
import 'package:fluent_cards/app/app.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const FluentCardsApp());
}
```

---

## Checklist da Etapa 5

- [ ] `lib/features/review/presentation/pages/review_page.dart` criado
- [ ] `lib/app/app.dart` criado
- [ ] `lib/main.dart` atualizado

---

## Conteúdos Complementares

- [Flutter BLoC Concepts (`BlocBuilder`, `BlocProvider`, `RepositoryProvider`)](https://bloclibrary.dev/flutter-bloc-concepts/) — diferença entre `context.read`, `context.watch` e `BlocBuilder`.
- [Dart 3 — Patterns e Switch Expressions](https://dart.dev/language/branches#switch-expressions) — como funciona o destructuring `ReviewCompleted(:final reviewedCount)` usado na `ReviewPage`.
- [Material Design 3 no Flutter](https://docs.flutter.dev/ui/design/material) — `ColorScheme.fromSeed`, `FilledButton`, `FilledButton.tonal` e superfícies Material 3.

**Próxima etapa:** [06-testes-automatizados.md](06-testes-automatizados.md)
