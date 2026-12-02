import 'dart:math' as math;

import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_cubit.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReviewCubit, ReviewState>(
      listenWhen: (previous, current) =>
          previous is! ReviewCompleted && current is ReviewCompleted,
      listener: (context, state) {
        HapticFeedback.mediumImpact();
      },
      builder: (context, state) {
        final canUndo = switch (state) {
          ReviewInProgress(:final canUndo) => canUndo,
          ReviewCompleted(:final canUndo) => canUndo,
          _ => false,
        };

        return Scaffold(
          appBar: AppBar(
            title: const Text('Revisão'),
            centerTitle: false,
            actions: [
              if (canUndo)
                IconButton(
                  tooltip: 'Desfazer avaliação',
                  onPressed: () async {
                    HapticFeedback.selectionClick();
                    final undone = await context
                        .read<ReviewCubit>()
                        .undoLastRating();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            undone
                                ? 'Última avaliação desfeita.'
                                : 'Não foi possível desfazer a avaliação.',
                          ),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                  },
                  icon: const Icon(Icons.undo_rounded),
                ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                child: switch (state) {
                  ReviewLoading() => const Center(
                    key: ValueKey('review-loading'),
                    child: CircularProgressIndicator(),
                  ),
                  ReviewEmpty() => _EmptyView(
                    key: const ValueKey('review-empty'),
                    onRefresh: () =>
                        context.read<ReviewCubit>().refreshDueCards(),
                  ),
                  ReviewCompleted(:final reviewedCount) => _CompletedView(
                    key: const ValueKey('review-completed'),
                    reviewedCount: reviewedCount,
                    onReload: () => context.read<ReviewCubit>().loadDueCards(),
                  ),
                  ReviewFailure(:final message) => _ErrorView(
                    key: const ValueKey('review-failure'),
                    message: message,
                    onRetry: () => context.read<ReviewCubit>().loadDueCards(),
                  ),
                  ReviewInProgress() => _ReviewSessionView(
                    key: const ValueKey('review-session'),
                    state: state,
                  ),
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReviewSessionView extends StatelessWidget {
  const _ReviewSessionView({super.key, required this.state});

  final ReviewInProgress state;

  void _reveal(BuildContext context) {
    HapticFeedback.selectionClick();
    context.read<ReviewCubit>().revealAnswer();
  }

  void _rate(BuildContext context, ReviewRating rating) {
    HapticFeedback.lightImpact();
    context.read<ReviewCubit>().rateCurrentCard(rating);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratingColors = theme.extension<ReviewRatingColors>()!;
    final cubit = context.read<ReviewCubit>();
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
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (card.tag != null) ...[
              const SizedBox(width: 12),
              // Tags are free text: a long one must shrink, not overflow.
              Flexible(
                child: Chip(
                  label: Text(
                    card.tag!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: progress),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) =>
                LinearProgressIndicator(value: value, minHeight: 6),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(animation);
              final scale = Tween<double>(
                begin: 0.97,
                end: 1.0,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: slide,
                  child: ScaleTransition(scale: scale, child: child),
                ),
              );
            },
            child: TweenAnimationBuilder<double>(
              key: ValueKey(card.id),
              tween: Tween<double>(end: state.isAnswerVisible ? 1 : 0),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeInOutCubic,
              builder: (context, value, _) {
                // Past the halfway point the back face is showing; it is
                // counter-rotated so its text is not mirrored.
                final showBack = value > 0.5;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(math.pi * value),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(showBack ? math.pi : 0),
                    child: _CardFace(
                      card: card,
                      showAnswer: showBack,
                      onTap: state.isAnswerVisible
                          ? null
                          : () => _reveal(context),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (state.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              state.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutCubic,
          child: !state.isAnswerVisible
              ? SizedBox(
                  key: const ValueKey('reveal-action'),
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _reveal(context),
                    child: const Text('Mostrar resposta'),
                  ),
                )
              : Row(
                  key: const ValueKey('rating-actions'),
                  children: [
                    Expanded(
                      child: _RatingButton(
                        label: 'Errei',
                        intervalLabel: cubit.previewIntervalFor(
                          card,
                          ReviewRating.again,
                        ),
                        foreground: ratingColors.againForeground,
                        background: ratingColors.againBackground,
                        onPressed: () => _rate(context, ReviewRating.again),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _RatingButton(
                        label: 'Bom',
                        intervalLabel: cubit.previewIntervalFor(
                          card,
                          ReviewRating.good,
                        ),
                        foreground: ratingColors.goodForeground,
                        background: ratingColors.goodBackground,
                        onPressed: () => _rate(context, ReviewRating.good),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _RatingButton(
                        label: 'Fácil',
                        intervalLabel: cubit.previewIntervalFor(
                          card,
                          ReviewRating.easy,
                        ),
                        foreground: ratingColors.easyForeground,
                        background: ratingColors.easyBackground,
                        onPressed: () => _rate(context, ReviewRating.easy),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _RatingButton extends StatelessWidget {
  const _RatingButton({
    required this.label,
    required this.intervalLabel,
    required this.foreground,
    required this.background,
    required this.onPressed,
  });

  final String label;
  final String intervalLabel;
  final Color foreground;
  final Color background;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                intervalLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foreground.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatefulWidget {
  const _EmptyView({super.key, required this.onRefresh});

  final Future<bool> Function() onRefresh;

  @override
  State<_EmptyView> createState() => _EmptyViewState();
}

class _EmptyViewState extends State<_EmptyView> {
  bool _isChecking = false;
  bool _checkedWithoutResult = false;

  Future<void> _refresh() async {
    if (_isChecking) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isChecking = true;
      _checkedWithoutResult = false;
    });
    // The query is instant; the short wait makes the check perceptible.
    final delay = Future<void>.delayed(const Duration(milliseconds: 500));
    final found = await widget.onRefresh();
    await delay;
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _checkedWithoutResult = !found;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline, size: 56),
          const SizedBox(height: 16),
          const Text(
            'Nenhum card pendente agora.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _isChecking ? null : _refresh,
            icon: _isChecking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: Text(_isChecking ? 'Verificando…' : 'Atualizar'),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _checkedWithoutResult
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Nenhum card novo ainda. Volte mais tarde.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _CompletedView extends StatelessWidget {
  const _CompletedView({
    super.key,
    required this.reviewedCount,
    required this.onReload,
  });

  final int reviewedCount;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.85, end: 1.0),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.emoji_events_rounded,
                size: 44,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              reviewedCount == 1
                  ? 'Sessão concluída! 1 card revisado.'
                  : 'Sessão concluída! $reviewedCount cards revisados.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Bom trabalho mantendo sua consistência diária.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onReload,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Verificar novos cards'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({super.key, required this.message, required this.onRetry});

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

class _CardFace extends StatelessWidget {
  const _CardFace({
    required this.card,
    required this.showAnswer,
    required this.onTap,
  });

  final Flashcard card;
  final bool showAnswer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        // Long phrases, a large system font or landscape must scroll inside
        // the card instead of overflowing it. The min height keeps short
        // content vertically centered.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.hasBoundedHeight
                    ? math.max(0, constraints.maxHeight - 48)
                    : 0,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    card.front,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  if (showAnswer) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Divider(),
                    ),
                    Text(
                      card.back,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(
                        'Toque no card para ver a tradução',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
