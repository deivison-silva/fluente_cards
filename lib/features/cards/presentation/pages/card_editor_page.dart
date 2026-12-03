import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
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

  /// Last proposal from the Portuguese panel (new cards only).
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
                if (!_isEditing) ...[
                  PortugueseAssistPanel(
                    onSuggestion: (suggestion) => setState(() {
                      _suggestion = suggestion;
                      _frontController.text = suggestion.english;
                      // The back keeps exactly what the user meant.
                      _backController.text = suggestion.portuguese;
                    }),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Confira e ajuste antes de salvar:',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 12),
                ],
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
                // How the front sounds, updated as it is typed.
                ValueListenableBuilder(
                  valueListenable: _frontController,
                  builder: (context, value, _) => value.text.trim().isEmpty
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 8, left: 12),
                          child: PronunciationView(
                            value.text,
                            textAlign: TextAlign.start,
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
