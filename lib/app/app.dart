import 'package:fluent_cards/app/app_shell.dart';
import 'package:fluent_cards/app/links/app_links.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/speech_input.dart';
import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:fluent_cards/features/backup/domain/backup_storage.dart';
import 'package:fluent_cards/features/backup/presentation/cubit/auto_backup_cubit.dart';
import 'package:fluent_cards/features/cards/data/deck_json_codec.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_translator.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_cubit.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_cubit.dart';
import 'package:fluent_cards/features/notifications/data/reminding_flashcard_repository.dart';
import 'package:fluent_cards/features/notifications/domain/reminder_scheduler.dart';
import 'package:fluent_cards/features/notifications/domain/review_notifier.dart';
import 'package:fluent_cards/features/onboarding/presentation/onboarding_page.dart';
import 'package:fluent_cards/features/profile/data/in_memory_profile_store.dart';
import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/domain/profile_store.dart';
import 'package:fluent_cards/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class FluentCardsApp extends StatefulWidget {
  const FluentCardsApp({
    super.key,
    this.repository,
    this.clock,
    this.initialTabIndex = 0,
    this.profileStore,
    this.initialProfile = const ProfileSettings(),
    this.notifier = const NoopReviewNotifier(),
    this.speaker = const NoopCardSpeaker(),
    this.speechInput = const NoopSpeechInput(),
    this.translator = const UnavailablePhraseTranslator(),
    this.phraseMemory,
    this.pronunciation,
    this.backupStorage = const NoopBackupStorage(),
    this.backupSettings,
    this.showOnboarding = false,
    this.links = const NoopAppLinks(),
  });

  final FlashcardRepository? repository;
  final DateTime Function()? clock;
  final int initialTabIndex;

  /// Where preferences are persisted; in memory when omitted (tests).
  final ProfileStore? profileStore;

  /// Settings already loaded from [profileStore], so the first frame uses the
  /// saved theme.
  final ProfileSettings initialProfile;
  final ReviewNotifier notifier;

  /// Reads card phrases aloud; silent when omitted (tests).
  final CardSpeaker speaker;

  /// Dictation and Portuguese → English translation for new cards; both
  /// unavailable when omitted (tests).
  final SpeechInput speechInput;
  final PhraseTranslator translator;

  /// The user's translation corrections; in memory when omitted (tests).
  final PhraseMemory? phraseMemory;

  /// IPA and Brazilian reading of the English phrases; none when omitted
  /// (tests).
  final PronunciationService? pronunciation;

  /// Daily backups into a folder the user picks; nowhere when omitted
  /// (tests), with settings in memory.
  final BackupStorage backupStorage;
  final BackupSettingsStore? backupSettings;

  /// Opens on the first-use tutorial (a fresh install) instead of Início.
  final bool showOnboarding;

  /// Browser, e-mail and app version; inert when omitted (tests).
  final AppLinks links;

  @override
  State<FluentCardsApp> createState() => _FluentCardsAppState();
}

class _FluentCardsAppState extends State<FluentCardsApp> {
  late final RemindingFlashcardRepository _repository;
  late final ReminderScheduler _scheduler;
  late final ProfileCubit _profileCubit;
  late final PhraseAssistant _phraseAssistant;
  late final PronunciationService _pronunciation =
      widget.pronunciation ?? PronunciationService.unavailable();
  late final AutoBackupCubit _autoBackup;
  late final AppLifecycleListener _lifecycle;
  late bool _onboarding = widget.showOnboarding;

  @override
  void initState() {
    super.initState();
    final baseRepository =
        widget.repository ?? InMemoryFlashcardRepository(clock: widget.clock);
    _scheduler = ReminderScheduler(
      repository: baseRepository,
      notifier: widget.notifier,
      settings: widget.initialProfile,
      clock: widget.clock,
    );
    _repository = RemindingFlashcardRepository(baseRepository, _scheduler);
    _profileCubit = ProfileCubit(
      store: widget.profileStore ?? InMemoryProfileStore(widget.initialProfile),
      scheduler: _scheduler,
      notifier: widget.notifier,
      initial: widget.initialProfile,
    );
    _phraseAssistant = PhraseAssistant(
      translator: widget.translator,
      memory: widget.phraseMemory ?? InMemoryPhraseMemory(),
      clock: widget.clock,
    );
    // Cards may have become due while the app was closed, and a reboot can
    // have dropped the pending alarm.
    _scheduler.reschedule();

    _autoBackup = AutoBackupCubit(
      storage: widget.backupStorage,
      settings: widget.backupSettings ?? InMemoryBackupSettingsStore(),
      exportJson: _exportDeckJson,
      clock: widget.clock,
    )..start();
    // Leaving the app saves today's reviews into today's backup.
    // A rating made just before leaving still updates the reminder.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _repository.flush();
        _autoBackup.onAppHidden();
      },
    );
  }

  Future<String> _exportDeckJson() async => DeckJsonCodec.encode(
    await _repository.getAllCards(),
    reviews: await _repository.getReviewLogs(),
    corrections: await _phraseAssistant.memory.all(),
    exportedAt: (widget.clock ?? DateTime.now)(),
  );

  void _finishOnboarding() {
    setState(() => _onboarding = false);
    _profileCubit.markOnboardingSeen();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _repository.dispose();
    _autoBackup.close();
    _profileCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = widget.clock;

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<FlashcardRepository>.value(value: _repository),
        RepositoryProvider<ReminderScheduler>.value(value: _scheduler),
        RepositoryProvider<CardSpeaker>.value(value: widget.speaker),
        RepositoryProvider<SpeechInput>.value(value: widget.speechInput),
        RepositoryProvider<PhraseAssistant>.value(value: _phraseAssistant),
        RepositoryProvider<PronunciationService>.value(value: _pronunciation),
        RepositoryProvider<AppLinks>.value(value: widget.links),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ProfileCubit>.value(value: _profileCubit),
          BlocProvider<AutoBackupCubit>.value(value: _autoBackup),
        ],
        child: BlocBuilder<ProfileCubit, ProfileSettings>(
          builder: (context, profile) => MaterialApp(
            title: 'Fluent Cards',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(seed: profile.accentColor),
            darkTheme: AppTheme.dark(seed: profile.accentColor),
            themeMode: profile.themeMode,
            home: _onboarding
                ? OnboardingPage(onDone: _finishOnboarding)
                : MultiBlocProvider(
                    providers: [
                      BlocProvider(
                        create: (context) => HomeCubit(
                          repository: context.read<FlashcardRepository>(),
                          clock: clock,
                        )..loadSummary(),
                      ),
                      BlocProvider(
                        create: (context) => ReviewCubit(
                          repository: context.read<FlashcardRepository>(),
                          scheduler: SpacedRepetitionScheduler(
                            clock: clock ?? DateTime.now,
                          ),
                          dailyGoal: () => _profileCubit.state.dailyGoal,
                        )..loadDueCards(),
                      ),
                      BlocProvider(
                        create: (context) => CardsLibraryCubit(
                          repository: context.read<FlashcardRepository>(),
                          phraseMemory: _phraseAssistant.memory,
                          clock: clock,
                        )..loadCards(),
                      ),
                    ],
                    child: AppShell(initialIndex: widget.initialTabIndex),
                  ),
          ),
        ),
      ),
    );
  }
}
