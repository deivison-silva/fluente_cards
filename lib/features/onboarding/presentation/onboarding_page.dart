import 'package:fluent_cards/features/cards/data/default_cards.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:fluent_cards/features/pronunciation/presentation/pronunciation_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// First-use tour: who the app is for and how each part works, so a new
/// user can tell in a minute whether it suits them.
///
/// Shown once on first launch and again from Perfil › Sobre.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.onDone});

  /// Finished or skipped.
  final VoidCallback onDone;

  static const samplePhrase = 'Could you walk me through this?';

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _page = 0;

  static const _pageCount = 5;

  bool get _isLast => _page == _pageCount - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    context.read<CardSpeaker>().stop();
    widget.onDone();
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_page + 1);
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    // No AppBar here to set the status bar, so Android would draw its dark
    // scrim over the page: keep it clear, with icons that read on it.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: AnimatedOpacity(
                    opacity: _isLast ? 0 : 1,
                    duration: const Duration(milliseconds: 150),
                    child: TextButton(
                      onPressed: _isLast ? null : _finish,
                      child: const Text('Pular'),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (page) {
                    context.read<CardSpeaker>().stop();
                    setState(() => _page = page);
                  },
                  children: const [
                    _WelcomeStep(),
                    _CreateStep(),
                    _PronunciationStep(),
                    _ReviewStep(),
                    _RoutineStep(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Row(
                  children: [
                    Semantics(
                      label: 'Passo ${_page + 1} de $_pageCount',
                      child: Row(
                        children: [
                          for (var i = 0; i < _pageCount; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.only(right: 6),
                              width: i == _page ? 22 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: i == _page
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outlineVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _next,
                      child: Text(_isLast ? 'Começar' : 'Próximo'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Layout ─────────────────────────────────────────────────────────────

/// One page of the tour: icon, title, lead text and the page's own content.
class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.title,
    required this.lead,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String lead;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: CircleAvatar(
              radius: 28,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                icon,
                size: 30,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            lead,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }
}

/// An icon and a line of text, for short lists.
class _Point extends StatelessWidget {
  const _Point(this.icon, this.text, {this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color ?? theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// A tinted box that stands for a bit of the app's own screen.
class _Sample extends StatelessWidget {
  const _Sample({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

// ── Pages ──────────────────────────────────────────────────────────────

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Step(
      icon: Icons.waving_hand_rounded,
      title: 'O inglês da daily, do code review e das reuniões',
      lead:
          'O Fluent Cards ajuda quem trabalha com tecnologia a guardar as '
          'frases que usa no trabalho e a treinar dizendo cada uma em inglês.',
      children: [
        const _Label('Combina com você se…'),
        const _Point(
          Icons.check_circle_rounded,
          'você lê documentação em inglês, mas trava para falar na daily, no '
          'code review ou numa entrevista;',
        ),
        const _Point(
          Icons.check_circle_rounded,
          'quer treinar as frases que você mesmo precisa usar;',
        ),
        const _Point(
          Icons.check_circle_rounded,
          'tem de 5 a 10 minutos por dia.',
        ),
        const SizedBox(height: 8),
        const _Label('Não é…'),
        _Point(
          Icons.remove_circle_outline_rounded,
          'um curso de gramática para começar do zero;',
          color: theme.colorScheme.outline,
        ),
        _Point(
          Icons.remove_circle_outline_rounded,
          'conversa com professor ou com outras pessoas.',
          color: theme.colorScheme.outline,
        ),
        const SizedBox(height: 8),
        const _Point(
          Icons.lock_outline_rounded,
          'Sem conta e sem anúncios. Seus cards ficam só no seu celular.',
        ),
      ],
    );
  }
}

class _CreateStep extends StatelessWidget {
  const _CreateStep();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return _Step(
      icon: Icons.mic_rounded,
      title: 'Crie cards falando português',
      lead:
          'Na Biblioteca, toque em "Novo card", fale a frase que você quer '
          'aprender e o app traduz para o inglês no próprio celular.',
      children: [
        _Sample(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.mic_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '“Posso compartilhar minha tela?”',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Icon(Icons.arrow_downward_rounded, size: 18),
              ),
              Text(
                'Can I share my screen?',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'De volta pro português: “Posso compartilhar minha tela?”',
                style: muted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Point(
          Icons.translate_rounded,
          'O inglês é traduzido de volta para você conferir se o sentido '
          'bateu.',
        ),
        const _Point(
          Icons.edit_rounded,
          'Ficou literal demais? Corrija a frente: o app guarda a sua versão '
          'e usa nas próximas vezes.',
        ),
        const _Point(
          Icons.sync_rounded,
          'Para mudar um card depois, toque no lápis: dá para traduzir de '
          'novo a partir do português.',
        ),
        const _Point(
          Icons.download_rounded,
          'Na primeira tradução, o app baixa o tradutor offline (uns 60 MB, '
          'uma vez só). Use o Wi-Fi se puder.',
        ),
      ],
    );
  }
}

class _PronunciationStep extends StatelessWidget {
  const _PronunciationStep();

  void _listen(BuildContext context, {bool slower = false}) {
    final pace = context.read<ProfileCubit>().state.voicePace;
    context.read<CardSpeaker>().speak(
      OnboardingPage.samplePhrase,
      rate: slower ? VoicePace.slowerRate : pace.rate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Step(
      icon: Icons.record_voice_over_rounded,
      title: 'Ouça e veja como se fala',
      lead:
          'Todo card mostra a pronúncia: o IPA dos dicionários e uma leitura '
          'aproximada para brasileiros, com a sílaba forte em maiúsculas.',
      children: [
        _Sample(
          child: Column(
            children: [
              Text(
                OnboardingPage.samplePhrase,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const PronunciationView(OnboardingPage.samplePhrase),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _listen(context),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const Text('Ouvir'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _listen(context, slower: true),
                    icon: const Icon(Icons.slow_motion_video_rounded),
                    label: const Text('Devagar'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Point(
          Icons.bolt_rounded,
          '"Na fala rápida" mostra como a frase soa de verdade: could you '
          'vira "couldja", want to vira "wanna".',
        ),
        const _Point(
          Icons.help_outline_rounded,
          'Não conhece os símbolos? O botão "?" ao lado da pronúncia explica '
          'cada um.',
        ),
        const _Point(
          Icons.speed_rounded,
          'A voz é a do seu celular. A velocidade se ajusta no Perfil.',
        ),
      ],
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratings = theme.extension<ReviewRatingColors>()!;

    Widget grade(String label, String when, Color color) => Expanded(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            when,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    return _Step(
      icon: Icons.school_rounded,
      title: 'Revise na hora certa',
      lead:
          'Em "Revisar", tente lembrar a frase, mostre a resposta e diga como '
          'foi. O app decide quando cada card volta, e a cada acerto ele '
          'demora mais para voltar.',
      children: [
        _Sample(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              grade('Errei', 'volta em 10 min', ratings.againForeground),
              const SizedBox(width: 8),
              grade('Bom', 'volta amanhã', ratings.goodForeground),
              const SizedBox(width: 8),
              grade('Fácil', 'volta em 4 dias', ratings.easyForeground),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Label('Quatro jeitos de revisar'),
        const _Point(
          Icons.menu_book_rounded,
          'Leitura: a frase aparece no card.',
        ),
        const _Point(
          Icons.headphones_rounded,
          'Escuta: a frase toca com o texto escondido, para treinar o ouvido.',
        ),
        const _Point(
          Icons.keyboard_rounded,
          'Ditado: você escreve o que ouviu e o app confere palavra por '
          'palavra.',
        ),
        const _Point(
          Icons.record_voice_over_rounded,
          'Fala: você vê a frase em português e diz em inglês. É o treino '
          'para não travar na hora de falar.',
        ),
        const _Point(
          Icons.undo_rounded,
          'Apertou errado? Dá para desfazer a última avaliação.',
        ),
      ],
    );
  }
}

class _RoutineStep extends StatelessWidget {
  const _RoutineStep();

  Future<void> _enableReminders(BuildContext context) async {
    final granted = await context.read<ProfileCubit>().setNotificationsEnabled(
      true,
    );
    if (!granted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sem permissão de notificação. Dá para ativar depois no Perfil.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<ProfileCubit>().state;

    return _Step(
      icon: Icons.event_repeat_rounded,
      title: 'Um pouco por dia, todo dia',
      lead:
          'Você já começa com $starterDeckSize frases do dia a dia em '
          'tecnologia, da daily à entrevista. As novas entram aos poucos, '
          'junto com as revisões, até completar a sua meta. Crie também as '
          'suas na Biblioteca.',
      children: [
        _Point(
          Icons.flag_rounded,
          'Meta diária: ${settings.dailyGoal} cards. Cumpriu? Dá para fazer '
          'uma rodada extra. A meta muda no Perfil.',
        ),
        const _Point(
          Icons.person_rounded,
          'O Perfil fica no seu avatar, no canto de cima da tela Início.',
        ),
        const _Point(
          Icons.backup_rounded,
          'Seus cards ficam só no celular: ative o backup automático em '
          'Perfil › Dados para não perder nada.',
        ),
        const _Point(
          Icons.replay_rounded,
          'Quer ver este tutorial de novo? Perfil › Sobre › Como usar o app.',
        ),
        const SizedBox(height: 12),
        _Sample(
          child: Row(
            children: [
              Icon(
                settings.notificationsEnabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  settings.notificationsEnabled
                      ? 'Lembretes ligados. O horário se ajusta no Perfil.'
                      : 'Quer um aviso quando houver cards para revisar?',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (!settings.notificationsEnabled) ...[
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () => _enableReminders(context),
                  child: const Text('Ativar'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
