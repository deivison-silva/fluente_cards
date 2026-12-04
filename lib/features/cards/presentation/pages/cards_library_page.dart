import 'dart:developer';

import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_cubit.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_state.dart';
import 'package:fluent_cards/features/cards/presentation/pages/card_editor_page.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CardsLibraryPage extends StatefulWidget {
  const CardsLibraryPage({super.key});

  @override
  State<CardsLibraryPage> createState() => _CardsLibraryPageState();
}

class _CardsLibraryPageState extends State<CardsLibraryPage> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    // The page is rebuilt on every tab switch while the cubit (and its active
    // query) survives, so the field must start with the current query.
    final state = context.read<CardsLibraryCubit>().state;
    _searchController = TextEditingController(
      text: state is CardsLibraryLoaded ? state.searchQuery : '',
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateCard() async {
    final result = await Navigator.of(context).push<CardFormResult>(
      MaterialPageRoute(builder: (_) => const CardEditorPage()),
    );
    if (!mounted || result == null) return;

    final created = await context.read<CardsLibraryCubit>().createCard(
      front: result.front,
      back: result.back,
      tag: result.tag,
    );
    if (!mounted || !created) return;
    await _confirmSaved(
      result,
      done: 'Card adicionado',
      plainDone: 'Card adicionado à biblioteca.',
    );
  }

  /// Learns from the panel's proposal (if any), then says so.
  Future<void> _confirmSaved(
    CardFormResult result, {
    required String done,
    required String plainDone,
  }) async {
    final learned = await _learnFrom(result);
    if (!mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (learned) {
            LearnOutcome.learned =>
              '$done. Guardei sua correção para as próximas traduções.',
            LearnOutcome.updated =>
              '$done. Atualizei sua versão salva dessa frase.',
            LearnOutcome.none => plainDone,
          }),
          duration: Duration(seconds: learned == LearnOutcome.none ? 2 : 3),
        ),
      );
  }

  /// The card is saved; learning the correction is a bonus that must never
  /// get in its way.
  Future<LearnOutcome> _learnFrom(CardFormResult result) async {
    final suggestion = result.suggestion;
    if (suggestion == null) return LearnOutcome.none;
    try {
      return await context.read<PhraseAssistant>().learn(
        suggestion,
        finalEnglish: result.front,
      );
    } catch (error) {
      log('FluentCards: failed to learn correction', error: error);
      return LearnOutcome.none;
    }
  }

  Future<void> _openEditCard(Flashcard card) async {
    final result = await Navigator.of(context).push<CardFormResult>(
      MaterialPageRoute(builder: (_) => CardEditorPage(initialCard: card)),
    );
    if (!mounted || result == null) return;

    final updated = await context.read<CardsLibraryCubit>().updateCard(
      card,
      front: result.front,
      back: result.back,
      tag: result.tag,
    );
    if (!mounted || !updated) return;
    await _confirmSaved(
      result,
      done: 'Alterações salvas',
      plainDone: 'Alterações salvas.',
    );
  }

  Future<void> _confirmDelete(Flashcard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir card?'),
        content: Text('Deseja remover "${card.front}" da biblioteca?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;
    final cubit = context.read<CardsLibraryCubit>();
    final deleted = await cubit.deleteCard(card.id);
    if (!mounted || !deleted) return;

    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Card removido.'),
          duration: const Duration(seconds: 5),
          // Snackbars with an action stay until dismissed by default; this
          // one would sit over "Novo card".
          persist: false,
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => cubit.restoreCard(card),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Biblioteca'), centerTitle: false),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateCard,
        icon: const Icon(Icons.add),
        label: const Text('Novo card'),
      ),
      body: SafeArea(
        child: BlocBuilder<CardsLibraryCubit, CardsLibraryState>(
          builder: (context, state) {
            return switch (state) {
              CardsLibraryLoading() => const Center(
                child: CircularProgressIndicator(),
              ),
              CardsLibraryFailure(:final message) => _LibraryErrorView(
                message: message,
                onRetry: () => context.read<CardsLibraryCubit>().loadCards(),
              ),
              CardsLibraryLoaded() => _LibraryLoadedView(
                state: state,
                searchController: _searchController,
                onSearchChanged: (value) =>
                    context.read<CardsLibraryCubit>().setSearchQuery(value),
                onTagSelected: (tag) =>
                    context.read<CardsLibraryCubit>().selectTag(tag),
                onEdit: _openEditCard,
                onDelete: _confirmDelete,
              ),
            };
          },
        ),
      ),
    );
  }
}

class _LibraryLoadedView extends StatelessWidget {
  const _LibraryLoadedView({
    required this.state,
    required this.searchController,
    required this.onSearchChanged,
    required this.onTagSelected,
    required this.onEdit,
    required this.onDelete,
  });

  final CardsLibraryLoaded state;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onTagSelected;
  final ValueChanged<Flashcard> onEdit;
  final ValueChanged<Flashcard> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tags = state.availableTags;
    final cards = state.filteredCards;
    final now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Buscar por frase, tradução ou tag...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: state.searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Limpar busca',
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                      icon: const Icon(Icons.close),
                    )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        if (tags.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Todas'),
                    selected: state.selectedTag == null,
                    onSelected: (_) => onTagSelected(null),
                  ),
                ),
                for (final tag in tags)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(tag),
                      selected: state.selectedTag == tag,
                      onSelected: (_) => onTagSelected(tag),
                    ),
                  ),
              ],
            ),
          ),
        if (state.errorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              state.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: state.allCards.isEmpty
              ? const _EmptyLibraryView(
                  message: 'Nenhum card cadastrado ainda.\nToque em "Novo card" para começar.',
                )
              : cards.isEmpty
              ? const _EmptyLibraryView(
                  message: 'Nenhum card encontrado para o filtro atual.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: cards.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final card = cards[index];
                    return _FlashcardListItem(
                      card: card,
                      now: now,
                      onEdit: () => onEdit(card),
                      onDelete: () => onDelete(card),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FlashcardListItem extends StatelessWidget {
  const _FlashcardListItem({
    required this.card,
    required this.now,
    required this.onEdit,
    required this.onDelete,
  });

  final Flashcard card;
  final DateTime now;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _reviewStatusLabel() {
    if (card.isDueAt(now)) {
      return 'Pendente agora';
    }
    final local = card.nextReviewAt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return 'Próx. revisão: $day/$month';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDue = card.isDueAt(now);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(card.front, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        card.back,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Editar card',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Excluir card',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (card.tag != null)
                  Chip(
                    label: Text(card.tag!),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                Text(
                  _reviewStatusLabel(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: isDue
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyLibraryView extends StatelessWidget {
  const _EmptyLibraryView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.style_outlined, size: 56),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _LibraryErrorView extends StatelessWidget {
  const _LibraryErrorView({required this.message, required this.onRetry});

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
