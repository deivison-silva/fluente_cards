import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_cubit.dart';
import 'package:fluent_cards/features/cards/presentation/pages/cards_library_page.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_cubit.dart';
import 'package:fluent_cards/features/home/presentation/pages/home_page.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_cubit.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:fluent_cards/features/review/presentation/pages/review_page.dart';
import 'package:fluent_cards/features/notifications/domain/reminder_scheduler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _selectedIndex;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    // Back from the background (e.g. the next morning): the visible tab must
    // not keep showing yesterday's due cards, streak or daily count. `onShow`
    // fires only after the app was hidden, not for the notification shade.
    _lifecycleListener = AppLifecycleListener(onShow: _refreshCurrentTab);
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  void _onDestinationSelected(int index) {
    if (index == _selectedIndex) return;
    // A phrase still being read must not follow the user to another tab.
    context.read<CardSpeaker>().stop();
    setState(() => _selectedIndex = index);
    _loadTab(index);
  }

  /// Daily goal already met: another round of up to a goal's worth of cards.
  void _startExtraReview() {
    setState(() => _selectedIndex = 1);
    context.read<ReviewCubit>().loadDueCards(extra: true);
  }

  void _loadTab(int index) {
    switch (index) {
      case 0:
        context.read<HomeCubit>().loadSummary();
      case 1:
        context.read<ReviewCubit>().loadDueCards();
      default:
        context.read<CardsLibraryCubit>().loadCards();
    }
  }

  void _refreshCurrentTab() {
    // Reminder may be stale (time passed, alarm dropped by the system).
    context.read<ReminderScheduler>().reschedule();
    // Reloading would throw away a review session that is still running.
    if (_selectedIndex == 1 &&
        context.read<ReviewCubit>().state is ReviewInProgress) {
      return;
    }
    _loadTab(_selectedIndex);
  }

  @override
  Widget build(BuildContext context) {
    final currentPage = switch (_selectedIndex) {
      0 => HomePage(
        key: const ValueKey('tab-home'),
        onStartReview: () => _onDestinationSelected(1),
        onStartExtraReview: _startExtraReview,
        onOpenLibrary: () => _onDestinationSelected(2),
      ),
      1 => const ReviewPage(key: ValueKey('tab-review')),
      _ => const CardsLibraryPage(key: ValueKey('tab-library')),
    };

    return PopScope(
      // Android back on Revisar/Biblioteca goes to Início before leaving.
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onDestinationSelected(0);
      },
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: currentPage,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onDestinationSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Início',
            ),
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school),
              label: 'Revisar',
            ),
            NavigationDestination(
              icon: Icon(Icons.library_books_outlined),
              selectedIcon: Icon(Icons.library_books),
              label: 'Biblioteca',
            ),
          ],
        ),
      ),
    );
  }
}
