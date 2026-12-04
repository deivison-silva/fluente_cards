import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:fluent_cards/features/phrase_assist/presentation/widgets/english_hints_view.dart';
import 'package:fluent_cards/features/phrase_assist/presentation/widgets/portuguese_assist_panel.dart';
import 'package:fluent_cards/features/pronunciation/presentation/pronunciation_view.dart';
import 'package:flutter/material.dart';

class CardFormResult {
  const CardFormResult({
    required this.front,
    required this.back,
    this.tag,
    this.suggestion,
  });

  final String front;
  final String back;
  final String? tag;

  /// The Portuguese-assist proposal the front started from, if any: the
  /// caller learns from what the user changed in it.
  final PhraseSuggestion? suggestion;
}

class CardEditorPage extends StatefulWidget {
  const CardEditorPage({super.key, this.initialCard});

  final Flashcard? initialCard;

  @override
  State<CardEditorPage> createState() => _CardEditorPageState();
}

class _CardEditorPageState extends State<CardEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _frontController;
  late final TextEditingController _backController;
  late final TextEditingController _tagController;

  bool get _isEditing => widget.initialCard != null;

  /// Last proposal from the Portuguese panel.
  PhraseSuggestion? _suggestion;

  @override
  void initState() {
    super.initState();
    _frontController = TextEditingController(
      text: widget.initialCard?.front ?? '',
    );
    _backController = TextEditingController(
      text: widget.initialCard?.back ?? '',
    );
    _tagController = TextEditingController(text: widget.initialCard?.tag ?? '');
  }

  @override
  void dispose() {
    _frontController.dispose();
    _backController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  /// Editing: drops the new translation and brings the card back as it was.
  void _restoreOriginal() {
    final card = widget.initialCard;
    if (card == null) return;
    setState(() {
      _suggestion = null;
      _frontController.text = card.front;
      _backController.text = card.back;
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final tag = _tagController.text.trim();
    Navigator.of(context).pop(
      CardFormResult(
        front: _frontController.text.trim(),
        back: _backController.text.trim(),
        tag: tag.isEmpty ? null : tag,
        suggestion: _suggestion,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar card' : 'Novo card')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortugueseAssistPanel(
                  initialText: widget.initialCard?.back ?? '',
                  title: _isEditing
                      ? 'Refazer a partir do português'
                      : 'Criar a partir do português',
                  subtitle: _isEditing
                      ? 'O verso já está aqui. Ajuste a frase (ou fale de '
                            'novo) e traduza outra vez.'
                      : 'Fale ou digite a frase que você quer aprender.',
                  onSuggestion: (suggestion) => setState(() {
                    _suggestion = suggestion;
                    _frontController.text = suggestion.english;
                    // The back keeps exactly what the user meant.
                    _backController.text = suggestion.portuguese;
                  }),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Confira e ajuste antes de salvar:',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    if (_isEditing && _suggestion != null)
                      TextButton.icon(
                        onPressed: _restoreOriginal,
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: const Text('Voltar ao original'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _frontController,
                  decoration: InputDecoration(
                    labelText: 'Frente (inglês)',
                    hintText: 'Ex.: Could you walk me through this?',
                    border: const OutlineInputBorder(),
                    helperText: _suggestion == null ? null : 'Pode corrigir à vontade: o app aprende a sua versão.',
                    helperMaxLines: 2,
                  ),
                  textInputAction: TextInputAction.next,
                  maxLines: 3,
                  minLines: 2,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Informe a frase em inglês.';
                    }
                    return null;
                  },
                ),
                // Grammar slips and how the front sounds, updated as it is
                // typed.
                ValueListenableBuilder(
                  valueListenable: _frontController,
                  builder: (context, value, _) => value.text.trim().isEmpty
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EnglishHintsView(value.text),
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 8,
                                  left: 12,
                                ),
                                child: PronunciationView(
                                  value.text,
                                  textAlign: TextAlign.start,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _backController,
                  decoration: const InputDecoration(
                    labelText: 'Verso (tradução)',
                    hintText: 'Ex.: Você pode me explicar isso passo a passo?',
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.next,
                  maxLines: 3,
                  minLines: 2,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Informe a tradução.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _tagController,
                  decoration: const InputDecoration(
                    labelText: 'Tag (opcional)',
                    hintText: 'Ex.: Trabalho, Tech, Reunião',
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submit,
                  child: Text(_isEditing ? 'Salvar alterações' : 'Criar card'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
