import 'package:fluent_cards/app/links/app_links.dart';
import 'package:fluent_cards/features/onboarding/presentation/onboarding_page.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/voice_help.dart';
import 'package:fluent_cards/features/backup/presentation/cubit/auto_backup_cubit.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/presentation/widgets/deck_backup_actions.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_cubit.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_state.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:fluent_cards/features/phrase_assist/presentation/pages/phrase_corrections_page.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:fluent_cards/features/pronunciation/presentation/pronunciation_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil'), centerTitle: false),
      body: SafeArea(
        child: BlocBuilder<ProfileCubit, ProfileSettings>(
          builder: (context, settings) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _ProfileHeader(settings: settings),
                const SizedBox(height: 16),
                _Section(
                  title: 'Metas',
                  children: [_DailyGoalTile(settings: settings)],
                ),
                _Section(
                  title: 'Revisão',
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.volume_up_outlined),
                      title: const Text('Ler cards em voz alta'),
                      subtitle: const Text(
                        'Fala a frase em inglês assim que o card aparece. '
                        'O botão de alto-falante funciona sempre.',
                      ),
                      value: settings.autoSpeak,
                      onChanged: (value) =>
                          context.read<ProfileCubit>().setAutoSpeak(value),
                    ),
                    const _VoiceStatusTile(),
                    const ListTile(
                      leading: Icon(Icons.headphones_outlined),
                      title: Text('Modo de revisão'),
                      subtitle: Text(
                        'Escuta: a frase toca com o texto escondido. Ditado: '
                        'você escreve o que ouviu. Fala: você vê o português '
                        'e diz em inglês. Também muda pelo ícone no topo da '
                        'revisão.',
                      ),
                    ),
                    // Chips, not segments: four labels do not fit side by
                    // side on a narrow phone, and chips wrap whole.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final mode in ReviewMode.values)
                            ChoiceChip(
                              label: Text(mode.label),
                              selected: settings.reviewMode == mode,
                              onSelected: (_) => context
                                  .read<ProfileCubit>()
                                  .setReviewMode(mode),
                            ),
                        ],
                      ),
                    ),
                    const ListTile(
                      leading: Icon(Icons.speed_rounded),
                      title: Text('Velocidade da voz'),
                    ),
                    // Full width: in the tile's subtitle the labels wrap
                    // mid-word on narrow phones.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: SegmentedButton<VoicePace>(
                        showSelectedIcon: false,
                        segments: [
                          for (final pace in VoicePace.values)
                            ButtonSegment(value: pace, label: Text(pace.label)),
                        ],
                        selected: {settings.voicePace},
                        onSelectionChanged: (selected) {
                          final pace = selected.single;
                          context.read<ProfileCubit>().setVoicePace(pace);
                          // Hear the choice right away.
                          context.read<CardSpeaker>().speak(
                            'Could you walk me through this?',
                            rate: pace.rate,
                          );
                        },
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.record_voice_over_outlined),
                      title: const Text('Como ler a pronúncia'),
                      subtitle: const Text(
                        'O que significam o IPA e a leitura aproximada no '
                        'verso dos cards.',
                      ),
                      onTap: () => showPronunciationLegend(context),
                    ),
                  ],
                ),
                const _Section(
                  title: 'Tradução',
                  children: [_CorrectionsTile()],
                ),
                _Section(
                  title: 'Aparência',
                  children: [_AppearanceTile(settings: settings)],
                ),
                _Section(
                  title: 'Notificações',
                  children: [_NotificationsTile(settings: settings)],
                ),
                const _Section(title: 'Dados', children: [_BackupTile()]),
                _Section(
                  title: 'Sobre',
                  children: [
                    ListTile(
                      leading: const Icon(Icons.tour_outlined),
                      title: const Text('Como usar o app'),
                      subtitle: const Text(
                        'O tutorial do primeiro uso: recursos e dicas.',
                      ),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (routeContext) => OnboardingPage(
                            onDone: () => Navigator.of(routeContext).pop(),
                          ),
                        ),
                      ),
                    ),
                    const _PrivacyTile(),
                    const _ContactTile(),
                    ListTile(
                      leading: const Icon(Icons.info_outline_rounded),
                      title: const Text('Licenças'),
                      subtitle: const Text(
                        'Inclui o dicionário de pronúncia CMU (Carnegie '
                        'Mellon University).',
                      ),
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: 'Fluent Cards',
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The privacy policy, in the browser; its address when there is none.
class _PrivacyTile extends StatelessWidget {
  const _PrivacyTile();

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.privacy_tip_outlined),
      title: const Text('Política de privacidade'),
      subtitle: const Text(
        'Seus cards ficam só no celular: sem conta, anúncios nem '
        'rastreamento.',
      ),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final opened = await context.read<AppLinks>().openUrl(
          AppInfo.privacyPolicyUrl,
        );
        if (!opened) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Abra no navegador: ${AppInfo.privacyPolicyUrl}'),
            ),
          );
        }
      },
    );
  }
}

/// Contact by e-mail, with the installed version (useful in a bug report).
class _ContactTile extends StatefulWidget {
  const _ContactTile();

  @override
  State<_ContactTile> createState() => _ContactTileState();
}

class _ContactTileState extends State<_ContactTile> {
  late final AppLinks _links = context.read<AppLinks>();
  String? _version;

  @override
  void initState() {
    super.initState();
    _links.appVersion().then((version) {
      if (mounted) setState(() => _version = version);
    });
  }

  Future<void> _write() async {
    final messenger = ScaffoldMessenger.of(context);
    final version = _version;
    final opened = await _links.sendEmail(
      AppInfo.contactEmail,
      subject: version == null ? 'Fluent Cards' : 'Fluent Cards $version',
    );
    if (opened) return;
    // No e-mail app: the address goes to the clipboard instead.
    await Clipboard.setData(const ClipboardData(text: AppInfo.contactEmail));
    messenger.showSnackBar(
      const SnackBar(content: Text('E-mail copiado: ${AppInfo.contactEmail}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final version = _version;
    return ListTile(
      leading: const Icon(Icons.mail_outline_rounded),
      title: const Text('Fale comigo'),
      subtitle: Text(
        version == null
            ? 'Dúvidas, ideias ou um erro? Mande um e-mail.'
            : 'Dúvidas, ideias ou um erro? Mande um e-mail. Versão $version.',
      ),
      onTap: _write,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: children),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.settings, this.radius = 32});

  final ProfileSettings settings;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = settings.accentColor;
    final initials = settings.initials;
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      foregroundColor:
          ThemeData.estimateBrightnessForColor(color) == Brightness.dark
          ? Colors.white
          : Colors.black,
      child: initials.isEmpty
          ? Icon(Icons.person_rounded, size: radius)
          : Text(
              initials,
              style: TextStyle(
                fontSize: radius * 0.75,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

class _ProfileHeader extends StatefulWidget {
  const _ProfileHeader({required this.settings});

  final ProfileSettings settings;

  @override
  State<_ProfileHeader> createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends State<_ProfileHeader> {
  int? _reviewCount;

  @override
  void initState() {
    super.initState();
    _loadReviewCount();
  }

  Future<void> _loadReviewCount() async {
    try {
      final timestamps = await context
          .read<FlashcardRepository>()
          .getReviewTimestamps();
      if (mounted) setState(() => _reviewCount = timestamps.length);
    } catch (_) {
      // The total is decorative; leave it as a dash.
    }
  }

  Future<void> _editName() async {
    final cubit = context.read<ProfileCubit>();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: widget.settings.displayName),
    );
    if (name != null) await cubit.setDisplayName(name);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = widget.settings;
    final home = context.watch<HomeCubit>().state;
    final streak = home is HomeLoaded ? '${home.currentStreakDays}d' : '–';
    final cards = home is HomeLoaded ? '${home.totalCount}' : '–';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                ProfileAvatar(settings: settings),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    settings.displayName.isEmpty
                        ? 'Seu nome'
                        : settings.displayName,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: settings.displayName.isEmpty
                          ? theme.colorScheme.onSurfaceVariant
                          : null,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Editar nome',
                  onPressed: _editName,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _MiniStat(label: 'Sequência', value: streak),
                _MiniStat(label: 'Cards', value: cards),
                _MiniStat(
                  label: 'Revisões',
                  value: _reviewCount?.toString() ?? '–',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Owns its controller so it is disposed only after the dialog's exit
/// animation (same reason as the import dialog).
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Seu nome'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'Como quer ser chamado?'),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// Entry to the user's translation corrections, with how many there are.
class _CorrectionsTile extends StatefulWidget {
  const _CorrectionsTile();

  @override
  State<_CorrectionsTile> createState() => _CorrectionsTileState();
}

class _CorrectionsTileState extends State<_CorrectionsTile> {
  late final PhraseAssistant _assistant = context.read<PhraseAssistant>();
  int? _count;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final count = (await _assistant.memory.all()).length;
      if (mounted) setState(() => _count = count);
    } catch (_) {
      // Only decorates the subtitle.
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const PhraseCorrectionsPage()),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final count = _count;
    return ListTile(
      leading: const Icon(Icons.spellcheck_rounded),
      title: const Text('Minhas correções'),
      subtitle: Text(switch (count) {
        null => 'Frases que você ensinou ao app.',
        0 => 'Corrija uma tradução ao criar um card e o app aprende.',
        1 => '1 frase que você ensinou ao app.',
        _ => '$count frases que você ensinou ao app.',
      }),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: _open,
    );
  }
}

/// Says whether the phone can read English aloud and, if not, opens the
/// right system screen. Checks again when the user comes back from it.
class _VoiceStatusTile extends StatefulWidget {
  const _VoiceStatusTile();

  @override
  State<_VoiceStatusTile> createState() => _VoiceStatusTileState();
}

class _VoiceStatusTileState extends State<_VoiceStatusTile> {
  late final CardSpeaker _speaker = context.read<CardSpeaker>();
  late final AppLifecycleListener _lifecycle;
  VoiceStatus? _status;

  @override
  void initState() {
    super.initState();
    _check();
    _lifecycle = AppLifecycleListener(onResume: () => _check(refresh: true));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check({bool refresh = false}) async {
    final status = await _speaker.checkVoice(refresh: refresh);
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = _status;
    if (status == null) {
      return const ListTile(
        leading: SizedBox.square(
          dimension: 24,
          child: Padding(
            padding: EdgeInsets.all(3),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        title: Text('Verificando voz…'),
      );
    }
    final ready = status == VoiceStatus.ready;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(
            ready ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            color: ready ? theme.colorScheme.primary : theme.colorScheme.error,
          ),
          title: Text(VoiceHelp.title(status)),
          subtitle: Text(VoiceHelp.detail(status)),
          trailing: ready
              ? IconButton(
                  tooltip: 'Testar voz',
                  onPressed: () => _speaker.speak('Hello! Ready to practice?'),
                  icon: const Icon(Icons.play_circle_outline_rounded),
                )
              : null,
        ),
        if (!ready)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: FilledButton.tonalIcon(
              onPressed: () => VoiceHelp.openSetup(
                ScaffoldMessenger.maybeOf(context),
                _speaker,
                status,
              ),
              icon: const Icon(Icons.download_rounded),
              label: Text(VoiceHelp.action(status)),
            ),
          ),
      ],
    );
  }
}

class _DailyGoalTile extends StatelessWidget {
  const _DailyGoalTile({required this.settings});

  final ProfileSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Meta diária: ${settings.dailyGoal} cards'),
          Slider(
            value: settings.dailyGoal.toDouble(),
            min: ProfileSettings.minDailyGoal.toDouble(),
            max: ProfileSettings.maxDailyGoal.toDouble(),
            divisions:
                (ProfileSettings.maxDailyGoal - ProfileSettings.minDailyGoal) ~/
                5,
            label: '${settings.dailyGoal}',
            onChanged: (value) =>
                context.read<ProfileCubit>().setDailyGoal(value.round()),
          ),
          Text(
            'Quantos cards entram na revisão de cada dia. Bateu a meta? '
            'Dá pra fazer uma rodada extra.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceTile extends StatelessWidget {
  const _AppearanceTile({required this.settings});

  final ProfileSettings settings;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProfileCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tema'),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Sistema')),
                ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Escuro')),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (value) => cubit.setThemeMode(value.first),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Cor de destaque'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < accentPalette.length; i++)
                Semantics(
                  button: true,
                  selected: i == settings.accentIndex,
                  label: 'Cor ${i + 1}',
                  child: InkResponse(
                    onTap: () => cubit.setAccent(i),
                    radius: 28,
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: accentPalette[i],
                      child: i == settings.accentIndex
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 20,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String formatMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

class _NotificationsTile extends StatelessWidget {
  const _NotificationsTile({required this.settings});

  final ProfileSettings settings;

  Future<void> _toggle(BuildContext context, bool enabled) async {
    final messenger = ScaffoldMessenger.of(context);
    final cubit = context.read<ProfileCubit>();
    final granted = await cubit.setNotificationsEnabled(enabled);
    if (!granted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Permissão de notificações negada. Ative nas configurações do sistema.',
            ),
            duration: const Duration(seconds: 6),
            // Snackbars with an action stay until dismissed by default.
            persist: false,
            action: SnackBarAction(
              label: 'Abrir',
              onPressed: cubit.openNotificationSettings,
            ),
          ),
        );
    }
  }

  Future<int?> _pickTime(BuildContext context, int initialMinutes) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: initialMinutes ~/ 60,
        minute: initialMinutes % 60,
      ),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProfileCubit>();
    final theme = Theme.of(context);

    return Column(
      children: [
        SwitchListTile(
          title: const Text('Lembretes de revisão'),
          subtitle: const Text('Aviso local, sem internet nem conta.'),
          value: settings.notificationsEnabled,
          onChanged: (value) => _toggle(context, value),
        ),
        if (settings.notificationsEnabled) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ReminderMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: ReminderMode.immediate,
                    label: Text('Assim que houver'),
                  ),
                  ButtonSegment(
                    value: ReminderMode.daily,
                    label: Text('Uma vez por dia'),
                  ),
                ],
                selected: {settings.reminderMode},
                onSelectionChanged: (value) =>
                    cubit.setReminderMode(value.first),
              ),
            ),
          ),
          if (settings.reminderMode == ReminderMode.daily)
            ListTile(
              title: const Text('Horário do lembrete'),
              trailing: Text(
                formatMinutes(settings.dailyReminderMinutes),
                style: theme.textTheme.titleMedium,
              ),
              onTap: () async {
                final minutes = await _pickTime(
                  context,
                  settings.dailyReminderMinutes,
                );
                if (minutes != null) {
                  await cubit.setDailyReminderMinutes(minutes);
                }
              },
            ),
          SwitchListTile(
            title: const Text('Horário de silêncio'),
            subtitle: const Text('Adia avisos que cairiam nesse período.'),
            value: settings.quietHoursEnabled,
            onChanged: cubit.setQuietHoursEnabled,
          ),
          if (settings.quietHoursEnabled) ...[
            ListTile(
              title: const Text('Começa às'),
              trailing: Text(
                formatMinutes(settings.quietStartMinutes),
                style: theme.textTheme.titleMedium,
              ),
              onTap: () async {
                final minutes = await _pickTime(
                  context,
                  settings.quietStartMinutes,
                );
                if (minutes != null) {
                  await cubit.setQuietHours(startMinutes: minutes);
                }
              },
            ),
            ListTile(
              title: const Text('Termina às'),
              trailing: Text(
                formatMinutes(settings.quietEndMinutes),
                style: theme.textTheme.titleMedium,
              ),
              onTap: () async {
                final minutes = await _pickTime(
                  context,
                  settings.quietEndMinutes,
                );
                if (minutes != null) {
                  await cubit.setQuietHours(endMinutes: minutes);
                }
              },
            ),
          ],
        ],
        ListTile(
          leading: const Icon(Icons.notifications_outlined),
          title: const Text('Notificações do sistema'),
          subtitle: const Text('Permissão, som e importância.'),
          onTap: cubit.openNotificationSettings,
        ),
        ListTile(
          leading: const Icon(Icons.battery_saver_outlined),
          title: const Text('Otimização de bateria'),
          subtitle: const Text(
            'Se os avisos atrasarem ou não chegarem, libere o app aqui.',
          ),
          onTap: cubit.openBatterySettings,
        ),
      ],
    );
  }
}

class _BackupTile extends StatelessWidget {
  const _BackupTile();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AutoBackupCubit>();
    return BlocBuilder<AutoBackupCubit, AutoBackupState>(
      builder: (context, state) {
        final theme = Theme.of(context);
        final problem = state.problem;
        return Column(
          children: [
            ListTile(
              leading: Icon(
                state.isOn
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
              ),
              title: const Text('Backup automático'),
              subtitle: Text(
                state.isOn
                    ? _onText(state)
                    : 'Desligado. Toque para escolher uma pasta do celular '
                          '(ex.: Documentos). Guarda uma cópia por dia, dos '
                          'últimos 7 dias.',
              ),
              isThreeLine: true,
              trailing: state.busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : state.isOn
                  ? PopupMenuButton<_BackupAction>(
                      tooltip: 'Opções do backup',
                      onSelected: (action) => switch (action) {
                        _BackupAction.now => _backupNow(context),
                        _BackupAction.folder => cubit.chooseFolder(),
                        _BackupAction.off => cubit.turnOff(),
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: _BackupAction.now,
                          child: Text('Fazer backup agora'),
                        ),
                        PopupMenuItem(
                          value: _BackupAction.folder,
                          child: Text('Trocar a pasta'),
                        ),
                        PopupMenuItem(
                          value: _BackupAction.off,
                          child: Text('Desligar'),
                        ),
                      ],
                    )
                  : null,
              onTap: state.isOn ? null : cubit.chooseFolder,
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
                child: Text(
                  problem,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Enviar uma cópia'),
              subtitle: const Text(
                'Para o Google Drive, e-mail… Protege seus cards se o '
                'celular for perdido.',
              ),
              onTap: cubit.share,
            ),
            ListTile(
              leading: const Icon(Icons.restore_rounded),
              title: const Text('Restaurar backup'),
              subtitle: const Text('De um arquivo, ou colando o JSON.'),
              onTap: () => importDeckFromDialog(context),
            ),
            ListTile(
              leading: const Icon(Icons.content_copy_rounded),
              title: const Text('Copiar backup (JSON)'),
              subtitle: const Text('Para a área de transferência.'),
              onTap: () => exportDeckToClipboard(context),
            ),
          ],
        );
      },
    );
  }

  Future<void> _backupNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await context.read<AutoBackupCubit>().backupNow()) {
      messenger.showSnackBar(const SnackBar(content: Text('Backup feito.')));
    }
  }

  static String _onText(AutoBackupState state) {
    final folder = state.folderLabel ?? 'pasta escolhida';
    final last = state.lastBackupAt;
    return 'Pasta: $folder. '
        '${last == null ? 'Ainda sem cópia.' : 'Último: ${_when(last)}.'} '
        'Guarda os últimos 7 dias.';
  }

  static String _when(DateTime at) {
    String two(int n) => n.toString().padLeft(2, '0');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final time = '${two(at.hour)}:${two(at.minute)}';
    if (day == today) return 'hoje às $time';
    if (day == today.subtract(const Duration(days: 1))) {
      return 'ontem às $time';
    }
    return '${two(at.day)}/${two(at.month)} às $time';
  }
}

enum _BackupAction { now, folder, off }
