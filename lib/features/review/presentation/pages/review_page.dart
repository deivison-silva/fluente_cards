import 'dart:math' as math;

import 'package:fluent_cards/app/copy/fun_copy.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/speech_input.dart';
import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:fluent_cards/features/pronunciation/presentation/pronunciation_view.dart';
import 'package:fluent_cards/app/speech/voice_help.dart';
import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:fluent_cards/app/widgets/confetti_burst.dart';
import 'package:fluent_cards/app/widgets/live_clock.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:fluent_cards/features/review/domain/dictation.dart';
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
              if (state is ReviewInProgress) const _ReviewModeButton(),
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
                                ? FunCopy.undone(DateTime.now().millisecond)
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
                  ReviewEmpty(goalReached: true, :final pendingBeyondGoal) =>
                    _GoalReachedView(
                      key: const ValueKey('review-goal-reached'),
                      pending: pendingBeyondGoal,
                      onExtraRound: () =>
                          context.read<ReviewCubit>().loadDueCards(extra: true),
                    ),
                  ReviewEmpty(:final nextDueAt) => _EmptyView(
                    key: const ValueKey('review-empty'),
                    nextDueAt: nextDueAt,
                    onRefresh: () =>
                        context.read<ReviewCubit>().refreshDueCards(),
                  ),
                  ReviewCompleted() => _CompletedView(
                    key: const ValueKey('review-completed'),
                    state: state,
                    onReload: () => context.read<ReviewCubit>().loadDueCards(),
                  ),
                  ReviewFailure(:final message) => _ErrorView(
                    key: const ValueKey('review-failure'),
                    message: message,
                    onRetry: () => context.read<ReviewCubit>().loadDueCards(),
                  ),
                  // A reload is a fresh session: new card state, new speech.
                  ReviewInProgress(:final session) => _ReviewSessionView(
                    key: ValueKey('review-session-$session'),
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

class _ReviewSessionView extends StatefulWidget {
  const _ReviewSessionView({super.key, required this.state});

  final ReviewInProgress state;

  @override
  State<_ReviewSessionView> createState() => _ReviewSessionViewState();
}

class _ReviewSessionViewState extends State<_ReviewSessionView> {
  late final CardSpeaker _speaker = context.read<CardSpeaker>();
  late final AppLifecycleListener _lifecycle;

  /// `null` while the first check runs.
  VoiceStatus? _voice;

  /// The "no English voice" warning shows at most once per session.
  bool _warned = false;

  /// Dictation and Fala: the user's English for the current card, and how
  /// it went.
  final _typed = TextEditingController();
  DictationResult? _dictation;

  ReviewInProgress get state => widget.state;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _recheckVoice);
    _prefetchPronunciation();
    _autoSpeak();
  }

  @override
  void didUpdateWidget(_ReviewSessionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new card reached (or the previous one back, after an undo).
    if (oldWidget.state.currentIndex != state.currentIndex) {
      _typed.clear();
      _dictation = null;
      _prefetchPronunciation();
      _autoSpeak();
    }
  }

  /// Transcribes this card and the next one ahead of the flip, so the back
  /// face mounts complete instead of growing a frame later, mid-animation.
  void _prefetchPronunciation() {
    final service = context.read<PronunciationService>();
    final end = math.min(state.currentIndex + 2, state.queue.length);
    for (var i = state.currentIndex; i < end; i++) {
      service.of(state.queue[i].front);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _typed.dispose();
    _speaker.stop();
    super.dispose();
  }

  /// Back from the settings: the voice may have just been installed.
  Future<void> _recheckVoice() async {
    final before = _voice;
    final status = await _speaker.checkVoice(refresh: true);
    if (!mounted || status == before) return;
    setState(() => _voice = status);
    // Also fires for the notification shade: only read again when the voice
    // has just become available.
    if (before != null && status == VoiceStatus.ready) _autoSpeak();
  }

  Future<void> _autoSpeak() async {
    final profile = context.read<ProfileCubit>().state;
    final mode = profile.reviewMode;
    // By ear, the phrase is the whole question: it always plays. In Fala it
    // is the answer: it waits for the reveal.
    if (!mode.hidesEnglish && (profile.autoSpeak || mode.byEar)) {
      await _speak(warn: !_warned);
    } else if (_voice == null) {
      // Still dim the speaker button right away when there is no voice.
      final status = await _speaker.checkVoice();
      if (mounted) setState(() => _voice = status);
    }
  }

  /// Reads the current card; without a voice, explains how to get one
  /// (always on a tap of the button, once per session when automatic).
  Future<void> _speak({bool warn = true, bool slower = false}) async {
    final spoken = await _speaker.speak(
      state.currentCard.front,
      rate: slower
          ? VoicePace.slowerRate
          : context.read<ProfileCubit>().state.voicePace.rate,
    );
    if (!mounted) return;
    final status = spoken ? VoiceStatus.ready : await _speaker.checkVoice();
    if (!mounted) return;
    if (status != _voice) setState(() => _voice = status);
    if (spoken || !warn) return;
    _warned = true;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(VoiceHelp.reviewWarning),
          duration: const Duration(seconds: 5),
          // With an action, snackbars stay until dismissed by default; this
          // one must not cover the rating buttons.
          persist: false,
          action: SnackBarAction(
            label: 'Configurar',
            // The session may be over by the time this is tapped: no
            // context from this widget here.
            onPressed: () => VoiceHelp.openSetup(messenger, _speaker, status),
          ),
        ),
      );
  }

  /// Dictation and Fala: compares the user's English, then shows the
  /// answer. In Fala, nothing said means just looking.
  void _check(BuildContext context, ReviewMode mode) {
    FocusScope.of(context).unfocus();
    final answer = _typed.text;
    setState(
      () => _dictation = mode == ReviewMode.speaking && answer.trim().isEmpty
          ? null
          : checkDictation(state.currentCard.front, answer),
    );
    _reveal(context);
    // Fala: now the right English can be heard.
    if (mode.hidesEnglish) _speak(warn: false);
  }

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
    // Without a voice there is nothing to listen to: the text shows.
    final hasVoice = _voice == null || _voice == VoiceStatus.ready;
    final chosen = context.select<ProfileCubit, ReviewMode>(
      (c) => c.state.reviewMode,
    );
    // Fala needs no voice: the user is the one speaking.
    final mode = hasVoice || !chosen.byEar ? chosen : ReviewMode.reading;

    return BlocListener<ProfileCubit, ProfileSettings>(
      listenWhen: (before, now) =>
          !before.reviewMode.byEar && now.reviewMode.byEar,
      // Just switched to listening: the hidden phrase must play now.
      listener: (context, _) {
        if (!state.isAnswerVisible) _speak();
      },
      child: Column(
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
            child: Stack(
              children: [
                // The deck under the card: two edges peeking out below it.
                const Positioned(
                  left: 22,
                  right: 22,
                  bottom: 0,
                  height: 48,
                  child: _DeckEdge(depth: 2),
                ),
                const Positioned(
                  left: 11,
                  right: 11,
                  bottom: _deckEdge / 2,
                  height: 48,
                  child: _DeckEdge(depth: 1),
                ),
                Positioned.fill(
                  bottom: _deckEdge,
                  // Repaints of the progress bar, buttons and cheer pill stay
                  // out of the card's layer, and vice versa.
                  child: RepaintBoundary(
                    child: _CardEntrance(
                      key: ValueKey('card-${state.currentIndex}-${card.id}'),
                      child: _FlipCard(
                        flipped: state.isAnswerVisible,
                        front: switch (mode) {
                          ReviewMode.listening => _ListeningFace(
                            onTap: () => _reveal(context),
                            onReplay: _speak,
                            onSlower: () => _speak(slower: true),
                          ),
                          ReviewMode.dictation => _DictationFace(
                            controller: _typed,
                            onSubmit: () => _check(context, mode),
                            onReplay: _speak,
                            onSlower: () => _speak(slower: true),
                          ),
                          ReviewMode.speaking => _SpeakingFace(
                            card: card,
                            controller: _typed,
                            onSubmit: () => _check(context, mode),
                          ),
                          ReviewMode.reading => _CardFace(
                            card: card,
                            showAnswer: false,
                            onTap: () => _reveal(context),
                          ),
                        },
                        back: _CardFace(
                          card: card,
                          showAnswer: true,
                          onTap: null,
                          dictation: _dictation,
                          spoken: mode == ReviewMode.speaking,
                        ),
                      ),
                    ),
                  ),
                ),
                // By ear, the card has its own buttons until it is revealed
                // (and these would sit on the dictation field).
                if (mode == ReviewMode.reading || state.isAnswerVisible)
                  // Side by side along the card's top edge, above its text
                  // (see _CardFace's top padding), never on it.
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _voice == null || _voice == VoiceStatus.ready
                            ? IconButton(
                                tooltip: 'Ouvir a frase',
                                onPressed: _speak,
                                icon: const Icon(Icons.volume_up_rounded),
                              )
                            : IconButton(
                                tooltip: 'Sem voz em inglês',
                                onPressed: _speak,
                                color: theme.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.5),
                                icon: const Icon(Icons.volume_off_rounded),
                              ),
                        if (_voice == null || _voice == VoiceStatus.ready)
                          IconButton(
                            tooltip: 'Ouvir devagar',
                            onPressed: () => _speak(slower: true),
                            icon: const Icon(Icons.slow_motion_video_rounded),
                          ),
                      ],
                    ),
                  ),
                Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: RepaintBoundary(
                    child: _CheerBanner(
                      // One event per card reached; rebuilds (e.g. revealing
                      // the answer) never replay it.
                      eventKey: state.currentIndex,
                      message: FunCopy.sessionCheer(
                        done: state.currentIndex,
                        total: state.totalCards,
                        combo: state.combo,
                        lastRating: state.lastRating,
                      ),
                    ),
                  ),
                ),
              ],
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
                    child: switch (mode) {
                      ReviewMode.dictation => FilledButton(
                        onPressed: () => _check(context, mode),
                        child: const Text('Conferir'),
                      ),
                      // Nothing said yet: just look at the answer.
                      ReviewMode.speaking => ValueListenableBuilder(
                        valueListenable: _typed,
                        builder: (context, value, _) => FilledButton(
                          onPressed: () => _check(context, mode),
                          child: Text(
                            value.text.trim().isEmpty
                                ? 'Mostrar resposta'
                                : 'Conferir',
                          ),
                        ),
                      ),
                      _ => FilledButton(
                        onPressed: () => _reveal(context),
                        child: const Text('Mostrar resposta'),
                      ),
                    },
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
      ),
    );
  }
}

/// Short slide-and-grow in for each new card. Only a transform animates (no
/// opacity layer, no rebuild of the card itself), which keeps low-end GPUs
/// at full frame rate.
/// The review card's corners: rounder than the other cards, so it reads as
/// the one you hold.
const _cardRadius = BorderRadius.all(Radius.circular(24));

/// How far the deck under the card shows below it.
const _deckEdge = 12.0;

ShapeBorder _cardShape(BuildContext context) => RoundedRectangleBorder(
  borderRadius: _cardRadius,
  side: BorderSide(
    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.65),
  ),
);

/// One card of the deck under the review card. Plain fills, no shadows:
/// cheap to paint on low-end phones.
class _DeckEdge extends StatelessWidget {
  const _DeckEdge({required this.depth});

  /// 1 is right under the card; 2 is the one below it.
  final int depth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base = theme.cardTheme.color ?? scheme.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(alpha: depth == 1 ? 0.10 : 0.05),
          base,
        ),
        borderRadius: _cardRadius,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
    );
  }
}

class _CardEntrance extends StatelessWidget {
  const _CardEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Transform.translate(
        offset: Offset((1 - t) * 28, 0),
        child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
      ),
    );
  }
}

/// 3D flip between two prebuilt faces. Each frame only updates a matrix:
/// the faces are built once and swapped a single time, at the halfway
/// point, so the card's text and layout are not redone 60 times a second.
class _FlipCard extends StatelessWidget {
  const _FlipCard({
    required this.flipped,
    required this.front,
    required this.back,
  });

  final bool flipped;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    final frontFace = RepaintBoundary(
      key: const ValueKey('front'),
      child: front,
    );
    final backFace = RepaintBoundary(key: const ValueKey('back'), child: back);
    if (MediaQuery.disableAnimationsOf(context)) {
      return flipped ? backFace : frontFace;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: flipped ? 1 : 0),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
      builder: (context, value, _) {
        final showBack = value > 0.5;
        // The back face gets an extra half turn so its text is not mirrored.
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(math.pi * value + (showBack ? math.pi : 0)),
          child: showBack ? backFace : frontFace,
        );
      },
    );
  }
}

class _GoalReachedView extends StatelessWidget {
  const _GoalReachedView({
    super.key,
    required this.pending,
    required this.onExtraRound,
  });

  final int pending;
  final VoidCallback onExtraRound;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.flag_rounded,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Meta do dia batida!',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              pending == 1
                  ? 'Ainda tem 1 card na fila. Se estiver no embalo, '
                        'dá pra fazer uma rodada extra.'
                  : 'Ainda tem $pending cards na fila. Se estiver no embalo, '
                        'dá pra fazer uma rodada extra.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.tonalIcon(
              onPressed: onExtraRound,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Rodada extra'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingButton extends StatefulWidget {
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
  State<_RatingButton> createState() => _RatingButtonState();
}

class _RatingButtonState extends State<_RatingButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A quick squeeze under the finger: the tap feels physical.
    return AnimatedScale(
      scale: _pressed ? 0.92 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
        color: widget.background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: widget.onPressed,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: widget.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.intervalLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: widget.foreground.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill that pops in over the card for a moment and fades away by itself.
/// Plays when [eventKey] changes and [message] is not null.
class _CheerBanner extends StatefulWidget {
  const _CheerBanner({required this.eventKey, required this.message});

  final Object eventKey;
  final String? message;

  @override
  State<_CheerBanner> createState() => _CheerBannerState();
}

class _CheerBannerState extends State<_CheerBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..addStatusListener(_onStatus);
  String? _shown;

  /// In the tree only while playing. In between, the pill is not built at
  /// all; while it plays, frames only touch its opacity and scale layers
  /// (no rebuilds), which matters on low-end GPUs.
  bool _visible = false;

  late final Animation<double> _opacity = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 12),
    TweenSequenceItem(tween: ConstantTween(1), weight: 70),
    TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 18),
  ]).animate(_controller);

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 0.6,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 16,
    ),
    TweenSequenceItem(tween: ConstantTween(1), weight: 84),
  ]).animate(_controller);

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didUpdateWidget(_CheerBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventKey != widget.eventKey) _play();
  }

  void _onStatus(AnimationStatus status) {
    final visible = status.isAnimating;
    if (visible != _visible && mounted) setState(() => _visible = visible);
  }

  void _play() {
    final message = widget.message;
    if (message == null) return;
    _shown = message;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (!_visible || shown == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return IgnorePointer(
      child: FadeTransition(
        opacity: _opacity,
        child: ScaleTransition(
          scale: _scale,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.inverseSurface,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(blurRadius: 10, color: Color(0x33000000)),
                ],
              ),
              child: Text(
                shown,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onInverseSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatefulWidget {
  const _EmptyView({
    super.key,
    required this.nextDueAt,
    required this.onRefresh,
  });

  final DateTime? nextDueAt;
  final Future<bool> Function() onRefresh;

  @override
  State<_EmptyView> createState() => _EmptyViewState();
}

class _EmptyViewState extends State<_EmptyView> {
  bool _isChecking = false;
  int _attempts = 0;

  Future<void> _refresh() async {
    if (_isChecking) return;
    HapticFeedback.selectionClick();
    setState(() => _isChecking = true);
    // The query is instant; the short wait makes the check perceptible.
    final delay = Future<void>.delayed(const Duration(milliseconds: 500));
    final found = await widget.onRefresh();
    await delay;
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      if (!found) _attempts++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nextDueAt = widget.nextDueAt;

    // Counts down "em X min" and, when the next card is due, loads it on
    // its own: no need to tap "Atualizar".
    return LiveClock(
      dueAt: nextDueAt,
      onDue: _autoRefresh,
      builder: (context, now) => _buildContent(context, theme, now, nextDueAt),
    );
  }

  Future<void> _autoRefresh() async {
    if (_isChecking) return;
    await widget.onRefresh();
  }

  Widget _buildContent(
    BuildContext context,
    ThemeData theme,
    DateTime now,
    DateTime? nextDueAt,
  ) {
    final subtitle = nextDueAt == null
        ? FunCopy.emptyDeckLine
        : FunCopy.nextCardLine(formatUntil(nextDueAt, now));

    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.elasticOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(
                Icons.check_circle_rounded,
                size: 64,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              FunCopy.emptyTitle(now.day),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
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
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _attempts == 0
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      key: ValueKey(_attempts),
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        FunCopy.nothingNew(_attempts - 1),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletedView extends StatelessWidget {
  const _CompletedView({
    super.key,
    required this.state,
    required this.onReload,
  });

  final ReviewCompleted state;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = context.select<ProfileCubit, int>((c) => c.state.dailyGoal);
    final seed = state.reviewedToday + state.correctCount;

    return ConfettiBurst(
      child: Center(
        child: SingleChildScrollView(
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
                  FunCopy.completionTitle(
                    correct: state.correctCount,
                    again: state.againCount,
                    seed: seed,
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  FunCopy.reviewedCards(state.reviewedCount),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SummaryChip(
                      icon: Icons.check_rounded,
                      label: state.correctCount == 1
                          ? '1 acerto'
                          : '${state.correctCount} acertos',
                    ),
                    if (state.againCount > 0)
                      _SummaryChip(
                        icon: Icons.replay_rounded,
                        label: state.againCount == 1
                            ? '1 pra reforçar'
                            : '${state.againCount} pra reforçar',
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  FunCopy.streakLine(state.streakDays),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  FunCopy.goalLine(
                    reviewedToday: state.reviewedToday,
                    goal: goal,
                  ),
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
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      visualDensity: VisualDensity.compact,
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
    this.dictation,
    this.spoken = false,
  });

  final Flashcard card;
  final bool showAnswer;
  final VoidCallback? onTap;

  /// How the dictation went, shown above the phrase.
  final DictationResult? dictation;

  /// [dictation] is what the user said in Fala, not what they heard.
  final bool spoken;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: _cardShape(context),
      child: InkWell(
        borderRadius: _cardRadius,
        onTap: onTap,
        // Long phrases, a large system font or landscape must scroll inside
        // the card instead of overflowing it. The min height keeps short
        // content vertically centered.
        child: LayoutBuilder(
          builder: (context, constraints) => _ScrollHints(
            topFade: 52,
            builder: (controller) => SingleChildScrollView(
              controller: controller,
              // Room at the top for the speaker buttons over the corner.
              padding: const EdgeInsets.fromLTRB(24, 52, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.hasBoundedHeight
                      ? math.max(0, constraints.maxHeight - 76)
                      : 0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showAnswer && dictation != null) ...[
                      _DictationResultView(dictation!, spoken: spoken),
                      const SizedBox(height: 20),
                    ],
                    Text(
                      card.front,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (showAnswer) ...[
                      const SizedBox(height: 12),
                      PronunciationView(card.front),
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
                          FunCopy.cardHint,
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
      ),
    );
  }
}

/// Scrolls a card's content and shows when part of it is hidden: a soft
/// fade over the edge that hides text, and the scrollbar while there is
/// something to scroll. Without them a long answer just looks cut off.
/// Plain gradients, no layers: cheap on low-end phones.
class _ScrollHints extends StatefulWidget {
  const _ScrollHints({required this.builder, this.topFade = 32});

  final Widget Function(ScrollController controller) builder;

  /// Height of the top fade: it also covers the room under the speaker
  /// buttons, so scrolled text does not run behind them.
  final double topFade;

  @override
  State<_ScrollHints> createState() => _ScrollHintsState();
}

class _ScrollHintsState extends State<_ScrollHints> {
  final _controller = ScrollController();
  var _moreAbove = false;
  var _moreBelow = false;

  @override
  void initState() {
    super.initState();
    // The first layout sends no notification: check once it is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _update(_controller.position);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update(ScrollMetrics metrics) {
    final above = metrics.extentBefore > 1;
    final below = metrics.extentAfter > 1;
    if (above != _moreAbove || below != _moreBelow) {
      setState(() {
        _moreAbove = above;
        _moreBelow = below;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.cardTheme.color ?? theme.colorScheme.surface;

    Widget fade({
      required Key key,
      required bool top,
      required double height,
    }) => Positioned(
      key: key,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [background, background.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        _update(n.metrics);
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          _update(n.metrics);
          return false;
        },
        child: Stack(
          children: [
            Scrollbar(
              controller: _controller,
              thumbVisibility: _moreAbove || _moreBelow,
              child: widget.builder(_controller),
            ),
            if (_moreAbove)
              fade(
                key: const ValueKey('card-more-above'),
                top: true,
                height: widget.topFade,
              ),
            if (_moreBelow)
              fade(
                key: const ValueKey('card-more-below'),
                top: false,
                height: 56,
              ),
          ],
        ),
      ),
    );
  }
}

/// Switches between reading, listening and dictation from the review.
class _ReviewModeButton extends StatelessWidget {
  const _ReviewModeButton();

  static IconData iconFor(ReviewMode mode) => switch (mode) {
    ReviewMode.reading => Icons.menu_book_outlined,
    ReviewMode.listening => Icons.headphones_rounded,
    ReviewMode.dictation => Icons.keyboard_alt_outlined,
    ReviewMode.speaking => Icons.record_voice_over_outlined,
  };

  static String hintFor(ReviewMode mode) => switch (mode) {
    ReviewMode.reading => 'Leitura: a frase aparece no card.',
    ReviewMode.listening => 'Escuta: ouça e tente entender antes de ler.',
    ReviewMode.dictation => 'Ditado: escreva o que ouviu e confira.',
    ReviewMode.speaking => 'Fala: veja em português e diga em inglês.',
  };

  @override
  Widget build(BuildContext context) {
    final current = context.select<ProfileCubit, ReviewMode>(
      (c) => c.state.reviewMode,
    );
    return PopupMenuButton<ReviewMode>(
      tooltip: 'Modo de revisão',
      icon: Icon(iconFor(current)),
      initialValue: current,
      onSelected: (mode) {
        HapticFeedback.selectionClick();
        context.read<ProfileCubit>().setReviewMode(mode);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(hintFor(mode)),
            ),
          );
      },
      itemBuilder: (_) => [
        for (final mode in ReviewMode.values)
          PopupMenuItem(
            value: mode,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(iconFor(mode)),
              title: Text(mode.label),
            ),
          ),
      ],
    );
  }
}

/// The front of a card in listening mode: the phrase is only heard.
class _ListeningFace extends StatelessWidget {
  const _ListeningFace({
    required this.onTap,
    required this.onReplay,
    required this.onSlower,
  });

  final VoidCallback onTap;
  final VoidCallback onReplay;
  final VoidCallback onSlower;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: _cardShape(context),
      child: InkWell(
        borderRadius: _cardRadius,
        onTap: onTap,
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
                children: [
                  Icon(
                    Icons.headphones_rounded,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ouça e tente entender',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: onReplay,
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Ouvir de novo'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onSlower,
                        icon: const Icon(Icons.slow_motion_video_rounded),
                        label: const Text('Devagar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Toque no card quando quiser ver a frase.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

/// The front of a card in dictation mode: hear it, type it.
class _DictationFace extends StatelessWidget {
  const _DictationFace({
    required this.controller,
    required this.onSubmit,
    required this.onReplay,
    required this.onSlower,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final VoidCallback onReplay;
  final VoidCallback onSlower;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: _cardShape(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          children: [
            Icon(
              Icons.keyboard_alt_outlined,
              size: 44,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Escreva o que ouviu',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: onReplay,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Ouvir de novo'),
                ),
                OutlinedButton.icon(
                  onPressed: onSlower,
                  icon: const Icon(Icons.slow_motion_video_rounded),
                  label: const Text('Devagar'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              // An English phrase on a Portuguese keyboard: corrections
              // would "fix" it into Portuguese, and hide what was heard.
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSubmit(),
              decoration: const InputDecoration(
                labelText: 'O que você ouviu',
                hintText: 'Em inglês, do jeito que entendeu',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The front of a card in Fala: the Portuguese shows, the user says the
/// English (or types it, where talking is not an option).
class _SpeakingFace extends StatefulWidget {
  const _SpeakingFace({
    required this.card,
    required this.controller,
    required this.onSubmit,
  });

  final Flashcard card;
  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  State<_SpeakingFace> createState() => _SpeakingFaceState();
}

class _SpeakingFaceState extends State<_SpeakingFace> {
  late final SpeechInput _speech = context.read<SpeechInput>();
  bool _listening = false;
  SpeechFailure? _failure;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    if (_listening) _speech.stop();
    super.dispose();
  }

  /// Typing after a failed attempt: the old message no longer applies.
  void _onTextChanged() {
    if (_failure != null && !_listening) setState(() => _failure = null);
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      return;
    }
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _listening = true;
      _failure = null;
    });
    await _speech.listen(
      language: SpeechLanguage.english,
      onText: (text) {
        if (!mounted) return;
        widget.controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      },
      onDone: (failure) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _failure = failure;
        });
        // Said something: check it right away.
        if (failure == null && widget.controller.text.trim().isNotEmpty) {
          widget.onSubmit();
        }
      },
    );
  }

  static String _message(SpeechFailure failure) => switch (failure) {
    SpeechFailure.permissionDenied =>
      'O app precisa do microfone pra ouvir você.',
    SpeechFailure.unavailable =>
      'Seu celular não tem reconhecimento de voz. Dá pra digitar a frase.',
    SpeechFailure.noMatch => 'Não entendi. Tenta de novo, com calma?',
    SpeechFailure.network =>
      'Sem internet pra reconhecer a voz. Digite a frase ou baixe o inglês '
          'offline em Configurações › Google › Voz.',
    SpeechFailure.other => 'O microfone falhou. Tenta de novo ou digite.',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failure = _failure;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: _cardShape(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          children: [
            Text(
              'Como se diz em inglês?',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.card.back,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.tonalIcon(
              onPressed: _toggleListening,
              style: _listening
                  ? FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.errorContainer,
                      foregroundColor: theme.colorScheme.onErrorContainer,
                    )
                  : null,
              icon: Icon(
                _listening ? Icons.stop_circle_rounded : Icons.mic_rounded,
              ),
              label: Text(_listening ? 'Parar' : 'Falar em inglês'),
            ),
            if (_listening) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(),
            ],
            if (failure != null) ...[
              const SizedBox(height: 10),
              Text(
                _message(failure),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              if (failure == SpeechFailure.permissionDenied)
                TextButton(
                  onPressed: _speech.openPermissionSettings,
                  child: const Text('Permitir microfone'),
                ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: widget.controller,
              enabled: !_listening,
              minLines: 1,
              maxLines: 3,
              // English on a Portuguese keyboard: see the dictation field.
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => widget.onSubmit(),
              decoration: InputDecoration(
                labelText: _listening ? 'Ouvindo…' : 'Ou digite em inglês',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Word by word: green heard, amber almost, red wrong or missing.
class _DictationResultView extends StatelessWidget {
  const _DictationResultView(this.result, {this.spoken = false});

  final DictationResult result;

  /// Said in Fala rather than heard in Ditado.
  final bool spoken;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<ReviewRatingColors>()!;
    final scheme = theme.colorScheme;
    final summary = spoken
        ? result.isPerfect
              ? 'Perfeito! Você disse tudo.'
              : result.heard == result.total && !result.hasExtras
              ? 'Quase perfeito! Confira o que está em amarelo.'
              : result.heard == 0
              ? 'Dessa vez não deu. Ouça e repita em voz alta.'
              : 'Você acertou ${result.heard} de ${result.total} palavras.'
        : result.isPerfect
        ? 'Perfeito! Você ouviu tudo.'
        : result.heard == result.total && !result.hasExtras
        ? 'Quase perfeito! Confira o que está em amarelo.'
        : result.heard == 0
        ? 'Dessa vez não deu. Ouça de novo com o texto.'
        : 'Você ouviu ${result.heard} de ${result.total} palavras.';

    Widget chip(DictationWord word) {
      final (Color fg, Color bg) = switch (word.mark) {
        DictationMark.correct => (
          colors.correctForeground,
          colors.correctBackground,
        ),
        DictationMark.almost => (
          const Color(0xFF8A5A00),
          const Color(0xFFFFF1C2),
        ),
        DictationMark.wrong || DictationMark.missing => (
          colors.againForeground,
          colors.againBackground,
        ),
        DictationMark.extra => (
          scheme.onSurfaceVariant,
          scheme.surfaceContainerHighest,
        ),
      };
      final label = switch (word.mark) {
        DictationMark.correct => word.expected!,
        DictationMark.almost || DictationMark.wrong => word.expected!,
        DictationMark.missing => word.expected!,
        DictationMark.extra => word.typed!,
      };
      final note = switch (word.mark) {
        DictationMark.almost || DictationMark.wrong => word.typed,
        DictationMark.missing => 'faltou',
        DictationMark.extra => 'sobrou',
        DictationMark.correct => null,
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
                decoration: word.mark == DictationMark.extra
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            if (note != null)
              Text(
                note,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg,
                  decoration:
                      word.mark == DictationMark.wrong ||
                          word.mark == DictationMark.almost
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Text(
          summary,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [for (final word in result.words) chip(word)],
        ),
      ],
    );
  }
}
