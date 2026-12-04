import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/speech_input.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_translator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Say (or type) a phrase in Portuguese and get the English card filled in.
///
/// The user's own earlier corrections come first; otherwise the phrase is
/// rewritten in standard Portuguese and translated on the phone, with the
/// English translated back so the meaning can be checked.
class PortugueseAssistPanel extends StatefulWidget {
  const PortugueseAssistPanel({
    super.key,
    required this.onSuggestion,
    this.initialText = '',
    this.title = 'Criar a partir do português',
    this.subtitle = 'Fale ou digite a frase que você quer aprender.',
  });

  /// A new English proposal for the card (its back is
  /// [PhraseSuggestion.portuguese], what the user meant).
  final ValueChanged<PhraseSuggestion> onSuggestion;

  /// Portuguese already in the field (editing: the card's back).
  final String initialText;
  final String title;
  final String subtitle;

  @override
  State<PortugueseAssistPanel> createState() => _PortugueseAssistPanelState();
}

enum _Phase { idle, listening, downloading, translating }

class _PortugueseAssistPanelState extends State<PortugueseAssistPanel> {
  late final SpeechInput _speech = context.read<SpeechInput>();
  late final PhraseAssistant _assistant = context.read<PhraseAssistant>();
  late final CardSpeaker _speaker = context.read<CardSpeaker>();
  late final _controller = TextEditingController(text: widget.initialText);

  _Phase _phase = _Phase.idle;
  String? _problem;
  SpeechFailure? _speechFailure;
  PhraseSuggestion? _suggestion;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    if (_phase == _Phase.listening) _speech.stop();
    _controller.dispose();
    super.dispose();
  }

  bool get _busy => _phase != _Phase.idle && _phase != _Phase.listening;

  // ── Dictation ────────────────────────────────────────────────────────

  Future<void> _toggleListening() async {
    if (_phase == _Phase.listening) {
      await _speech.stop();
      return;
    }
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = _Phase.listening;
      _problem = null;
      _speechFailure = null;
    });
    await _speech.listen(
      onText: (text) {
        if (!mounted) return;
        _controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      },
      onDone: (failure) {
        if (!mounted) return;
        setState(() {
          _phase = _Phase.idle;
          _speechFailure = failure;
          _problem = failure == null ? null : _speechMessage(failure);
        });
        // Said something: go straight to the English.
        if (failure == null && _controller.text.trim().isNotEmpty) {
          _suggest();
        }
      },
    );
  }

  static String _speechMessage(SpeechFailure failure) => switch (failure) {
    SpeechFailure.permissionDenied =>
      'O app precisa do microfone pra ouvir você.',
    SpeechFailure.unavailable =>
      'Seu celular não tem reconhecimento de voz. Dá pra digitar a frase.',
    SpeechFailure.noMatch => 'Não entendi. Tenta de novo, falando com calma?',
    SpeechFailure.network =>
      'Sem internet pra reconhecer a voz. Digite a frase ou baixe o '
          'português offline em Configurações › Google › Voz.',
    SpeechFailure.other => 'O microfone falhou. Tenta de novo ou digite.',
  };

  // ── Suggestion ───────────────────────────────────────────────────────

  /// The user's saved version when there is one, else the translation.
  Future<void> _suggest() async {
    final portuguese = _controller.text.trim();
    if (portuguese.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _problem = null);

    final saved = await _assistant.recall(portuguese);
    if (!mounted) return;
    if (saved != null) {
      _show(saved);
      return;
    }
    await _translate(portuguese);
  }

  /// Machine translation, even when a saved version exists (the user asked
  /// to compare).
  Future<void> _translate(String portuguese) async {
    if (!await _ensureTranslator()) return;
    setState(() => _phase = _Phase.translating);
    try {
      final suggestion = await _assistant.translate(portuguese);
      if (!mounted) return;
      setState(() => _phase = _Phase.idle);
      _show(suggestion);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.idle;
        _problem = 'Não consegui traduzir. Tenta de novo?';
      });
    }
  }

  void _show(PhraseSuggestion suggestion) {
    HapticFeedback.lightImpact();
    setState(() => _suggestion = suggestion);
    widget.onSuggestion(suggestion);
    _speaker.speak(suggestion.english);
  }

  /// Back to the saved version after looking at the machine one.
  void _useSaved(PhraseCorrection saved) {
    final current = _suggestion;
    if (current == null) return;
    _show(
      PhraseSuggestion(
        portuguese: current.portuguese,
        normalized: current.normalized,
        english: saved.english,
        origin: SuggestionOrigin.memory,
        saved: saved,
        related: current.related,
      ),
    );
  }

  /// Makes sure the translation packs are on the phone, asking before the
  /// one-off download. Returns `false` (with [_problem] set) otherwise.
  Future<bool> _ensureTranslator() async {
    final status = await _assistant.translator.status();
    if (!mounted) return false;
    switch (status) {
      case TranslatorStatus.ready:
        return true;
      case TranslatorStatus.unavailable:
        setState(
          () => _problem = _withDetail(
            'Tradução offline indisponível neste celular.',
          ),
        );
        return false;
      case TranslatorStatus.needsDownload:
        if (!await _confirmDownload() || !mounted) return false;
        setState(() => _phase = _Phase.downloading);
        final ok = await _assistant.translator.download();
        if (!mounted) return false;
        setState(() {
          _phase = _Phase.idle;
          if (!ok) {
            _problem = _withDetail(
              'Não consegui baixar a tradução. Confira a internet e tente '
              'de novo.',
            );
          }
        });
        return ok;
    }
  }

  /// [message] plus the translator's own error, so a failure on the phone
  /// can be told apart from the next one.
  String _withDetail(String message) {
    final detail = _assistant.translator.lastError;
    return detail == null ? message : '$message\n($detail)';
  }

  Future<bool> _confirmDownload() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Baixar tradução offline?'),
        content: const Text(
          'São uns 60 MB, uma vez só. Depois a tradução funciona sem '
          'internet e de graça. Se puder, use o Wi-Fi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Agora não'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Baixar'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  // ── UI ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final listening = _phase == _Phase.listening;
    final canSuggest = _controller.text.trim().isNotEmpty && !_busy;
    final suggestion = _suggestion;

    return Card(
      elevation: 0,
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.translate_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              enabled: !_busy,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _suggest(),
              decoration: InputDecoration(
                labelText: 'Em português',
                hintText: listening
                    ? 'Ouvindo…'
                    : 'Ex.: Pode me mandar isso por e-mail?',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: listening ? 'Parar de ouvir' : 'Falar em português',
                  onPressed: _busy ? null : _toggleListening,
                  color: listening ? theme.colorScheme.error : null,
                  icon: Icon(
                    listening ? Icons.stop_circle_rounded : Icons.mic_rounded,
                  ),
                ),
              ),
            ),
            if (listening) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: canSuggest ? _suggest : null,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded),
              label: Text(switch (_phase) {
                _Phase.downloading => 'Baixando tradução…',
                _Phase.translating => 'Traduzindo…',
                _ => 'Traduzir para inglês',
              }),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 10),
              Text(
                _problem!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              if (_speechFailure == SpeechFailure.permissionDenied)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _speech.openPermissionSettings,
                    child: const Text('Permitir microfone'),
                  ),
                ),
            ],
            if (suggestion != null) ...[
              const SizedBox(height: 12),
              _SuggestionDetails(
                suggestion: suggestion,
                busy: _busy,
                onListen: () => _speaker.speak(suggestion.english),
                onShowMachine: () => _translate(suggestion.portuguese),
                onUseSaved: _useSaved,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Where the English came from and what to check before saving.
class _SuggestionDetails extends StatelessWidget {
  const _SuggestionDetails({
    required this.suggestion,
    required this.busy,
    required this.onListen,
    required this.onShowMachine,
    required this.onUseSaved,
  });

  final PhraseSuggestion suggestion;
  final bool busy;
  final VoidCallback onListen;
  final VoidCallback onShowMachine;
  final ValueChanged<PhraseCorrection> onUseSaved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fromMemory = suggestion.origin == SuggestionOrigin.memory;
    final confirmed = suggestion.meaningConfirmed;
    final accent = fromMemory || confirmed
        ? theme.colorScheme.primary
        : theme.colorScheme.tertiary;
    final saved = suggestion.saved;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            fromMemory
                ? Icons.star_rounded
                : confirmed
                ? Icons.verified_rounded
                : Icons.info_outline_rounded,
            color: accent,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fromMemory
                      ? 'Sua versão salva'
                      : confirmed
                      ? 'O sentido bate'
                      : 'Confira se o sentido bate',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                if (suggestion.normalized.changed)
                  Text(
                    'Entendi como: “${suggestion.normalized.text}”',
                    style: theme.textTheme.bodySmall,
                  ),
                if (fromMemory)
                  Text(
                    'Você corrigiu essa frase antes; usei a sua versão.',
                    style: theme.textTheme.bodySmall,
                  )
                else ...[
                  Text(
                    'De volta pro português: '
                    '“${suggestion.backToPortuguese}”',
                    style: theme.textTheme.bodySmall,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      confirmed
                          // The round trip cannot see word order or tense.
                          ? 'A volta confere o sentido, não a gramática. Se '
                                'algo soar estranho, corrija a frente: o app '
                                'guarda a sua versão.'
                          : 'Se ficou literal demais, corrija a frente '
                                'abaixo: o app guarda a sua versão para as '
                                'próximas vezes.',
                      style: muted,
                    ),
                  ),
                ],
                for (final related in suggestion.related)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Você já corrigiu “${related.portuguese}” → '
                      '${related.english}',
                      style: muted,
                    ),
                  ),
                if (fromMemory)
                  TextButton(
                    onPressed: busy ? null : onShowMachine,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Ver tradução automática'),
                  )
                else if (saved != null)
                  TextButton(
                    onPressed: () => onUseSaved(saved),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text('Usar minha versão: ${saved.english}'),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ouvir em inglês',
            onPressed: onListen,
            icon: const Icon(Icons.volume_up_rounded),
          ),
        ],
      ),
    );
  }
}
