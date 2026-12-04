import 'package:fluent_cards/app/copy/fun_copy.dart';
import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:fluent_cards/app/widgets/live_clock.dart';
import 'package:fluent_cards/features/backup/presentation/cubit/auto_backup_cubit.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_cubit.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_cubit.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_state.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:fluent_cards/features/profile/presentation/pages/profile_page.dart';
import 'package:fluent_cards/features/review/domain/daily_queue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onStartReview,
    required this.onOpenLibrary,
    this.onStartExtraReview,
  });

  final VoidCallback onStartReview;
  final VoidCallback onOpenLibrary;
  final VoidCallback? onStartExtraReview;

  Future<void> _openProfile(BuildContext context) async {
    // The route sits above the cubits (they live under `home`), so hand them
    // over explicitly.
    final home = context.read<HomeCubit>();
    final library = context.read<CardsLibraryCubit>();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: home),
            BlocProvider.value(value: library),
          ],
          child: const ProfilePage(),
        ),
      ),
    );
    // A backup may have been imported meanwhile.
    home.loadSummary();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fluent Cards'),
        centerTitle: false,
        actions: [
          BlocBuilder<ProfileCubit, ProfileSettings>(
            builder: (context, settings) => IconButton(
              tooltip: 'Perfil',
              onPressed: () => _openProfile(context),
              icon: ProfileAvatar(settings: settings, radius: 17),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<HomeCubit, HomeState>(
          builder: (context, state) {
            return switch (state) {
              HomeLoading() => const Center(child: CircularProgressIndicator()),
              HomeFailure(:final message) => _HomeErrorView(
                message: message,
                onRetry: () => context.read<HomeCubit>().loadSummary(),
              ),
              HomeLoaded() => _HomeLoadedView(
                state: state,
                onStartReview: onStartReview,
                onStartExtraReview: onStartExtraReview ?? onStartReview,
                onOpenLibrary: onOpenLibrary,
              ),
            };
          },
        ),
      ),
    );
  }
}

class _HomeLoadedView extends StatelessWidget {
  const _HomeLoadedView({
    required this.state,
    required this.onStartReview,
    required this.onStartExtraReview,
    required this.onOpenLibrary,
  });

  final HomeLoaded state;
  final VoidCallback onStartReview;
  final VoidCallback onStartExtraReview;
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final profile = context.watch<ProfileCubit>().state;
    // Derived here, not in the cubit: a goal changed in the profile shows up
    // right away, without reloading anything.
    final queue = DailyQueueSummary.of(
      learningDue: state.learningDueCount,
      otherDue: state.dueCount - state.learningDueCount,
      goal: profile.dailyGoal,
      reviewedToday: state.reviewedTodayCount,
      upcomingNew: state.upcomingNewCount,
    );

    // Keeps "Próxima rodada em X" and the greeting current, and reloads the
    // summary as soon as the next card becomes due.
    return LiveClock(
      clock: context.read<HomeCubit>().clock,
      dueAt: state.nextScheduledReviewAt,
      onDue: () => context.read<HomeCubit>().loadSummary(),
      builder: (context, now) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          if (profile.displayName.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                FunCopy.greeting(profile.displayName, now),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          _DailyHeroCard(
            state: state,
            queue: queue,
            onStartExtraReview: onStartExtraReview,
            nextReviewLabel: state.nextScheduledReviewAt == null
                ? null
                : formatUntil(state.nextScheduledReviewAt!, now),
            onStartReview: onStartReview,
            onOpenLibrary: onOpenLibrary,
          ),
          if (_BackupNudge.shows(
            backup: context.watch<AutoBackupCubit>().state,
            profile: profile,
            home: state,
            now: now,
          )) ...[
            const SizedBox(height: 12),
            _BackupNudge(now: now),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Sequência',
                  value: '${state.currentStreakDays}d',
                  icon: Icons.local_fire_department_outlined,
                  energetic: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  label: 'Hoje',
                  value: '${state.reviewedTodayCount}',
                  icon: Icons.bolt_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  label: 'No deck',
                  value: '${state.totalCount}',
                  icon: Icons.style_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _DailyGoalCard(
            reviewed: state.reviewedTodayCount,
            goal: profile.dailyGoal,
          ),
          if (state.dueByTag.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Pendentes por tag',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in state.dueByTag.entries)
                  Chip(
                    label: Text('${entry.key} (${entry.value})'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onOpenLibrary,
            icon: const Icon(Icons.library_books_outlined),
            label: const Text('Gerenciar biblioteca'),
          ),
        ],
      ),
    );
  }
}

class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard({required this.reviewed, required this.goal});

  final int reviewed;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final energy = theme.extension<EnergyColors>()!;
    final reached = reviewed >= goal;
    final progress = (reviewed / goal).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  reached ? Icons.flag_rounded : Icons.flag_outlined,
                  color: energy.accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    FunCopy.goalProgress(reviewed: reviewed, goal: goal),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progress),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  color: energy.accent,
                  backgroundColor: energy.container,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyHeroCard extends StatelessWidget {
  const _DailyHeroCard({
    required this.state,
    required this.queue,
    required this.nextReviewLabel,
    required this.onStartReview,
    required this.onStartExtraReview,
    required this.onOpenLibrary,
  });

  final HomeLoaded state;
  final DailyQueueSummary queue;
  final String? nextReviewLabel;
  final VoidCallback onStartReview;
  final VoidCallback onStartExtraReview;
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (state.totalCount == 0) {
      return Card(
        elevation: 0,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Seu deck está vazio', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                'Cadastre suas primeiras frases em inglês para iniciar a prática diária.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onOpenLibrary,
                icon: const Icon(Icons.add),
                label: const Text('Adicionar primeiro card'),
              ),
            ],
          ),
        ),
      );
    }

    // Nothing due and no new card left to fill the goal.
    if (state.dueCount == 0 && queue.today == 0) {
      return Card(
        elevation: 0,
        color: theme.colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.emoji_events_outlined,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Tudo em dia!',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                FunCopy.allDoneHome(nextReviewLabel, DateTime.now().day),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (queue.today == 0) {
      return _GoalReachedCard(
        pending: queue.beyondGoal,
        onStartExtraReview: onStartExtraReview,
      );
    }

    final dueText = queue.today == 1
        ? '1 card pra hoje'
        : '${queue.today} cards pra hoje';

    return Card(
      elevation: 0,
      color: theme.colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              dueText,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              FunCopy.dueNudge(queue.today + DateTime.now().day),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            if (queue.beyondGoal > 0) ...[
              const SizedBox(height: 4),
              Text(
                '+${queue.beyondGoal} na fila depois da meta',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer.withValues(
                    alpha: 0.75,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onStartReview,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Iniciar revisão'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalReachedCard extends StatelessWidget {
  const _GoalReachedCard({
    required this.pending,
    required this.onStartExtraReview,
  });

  final int pending;
  final VoidCallback onStartExtraReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onColor = theme.colorScheme.onSecondaryContainer;
    return Card(
      elevation: 0,
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.flag_rounded, color: onColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Meta do dia batida!',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: onColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              pending == 1
                  ? 'Ainda tem 1 card na fila. Topa uma rodada extra?'
                  : 'Ainda tem $pending cards na fila. Topa uma rodada extra?',
              style: theme.textTheme.bodyMedium?.copyWith(color: onColor),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: onStartExtraReview,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Rodada extra'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    this.energetic = false,
  });

  final String label;
  final String value;
  final IconData icon;

  /// Drawn in the energy accent: the streak, not a plain count.
  final bool energetic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = energetic
        ? theme.extension<EnergyColors>()!.accent
        : theme.colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeErrorView extends StatelessWidget {
  const _HomeErrorView({required this.message, required this.onRetry});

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

/// Asks to turn on the daily backup once there is something to lose: the
/// cards and their history live only on the phone.
class _BackupNudge extends StatelessWidget {
  const _BackupNudge({required this.now});

  final DateTime now;

  static const snooze = Duration(days: 7);

  /// Off, the user has already reviewed (so there is history to keep), and
  /// not put off with "Agora não".
  static bool shows({
    required AutoBackupState backup,
    required ProfileSettings profile,
    required HomeLoaded home,
    required DateTime now,
  }) {
    if (!backup.loaded || backup.isOn) return false;
    if (home.currentStreakDays == 0 && home.reviewedTodayCount == 0) {
      return false;
    }
    final until = profile.backupNudgeSnoozedUntil;
    return until == null || !now.isBefore(until);
  }

  Future<void> _turnOn(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final turnedOn = await context.read<AutoBackupCubit>().chooseFolder();
    if (!turnedOn) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Backup automático ligado. Um arquivo por dia.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      color: scheme.secondaryContainer.withValues(alpha: 0.7),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.cloud_upload_outlined, color: scheme.secondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Proteja seus cards',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Eles ficam só neste celular. Escolha uma pasta e o '
                        'app guarda uma cópia por dia, que continua lá mesmo '
                        'se você desinstalar o app.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => context
                        .read<ProfileCubit>()
                        .snoozeBackupNudge(now.add(snooze)),
                    child: const Text('Agora não'),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _turnOn(context),
                    child: const Text('Ativar backup'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
