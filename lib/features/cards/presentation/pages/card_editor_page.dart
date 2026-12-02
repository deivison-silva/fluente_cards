import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:flutter/material.dart';

class CardFormResult {
  const CardFormResult({required this.front, required this.back, this.tag});

  final String front;
  final String back;
  final String? tag;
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
                TextFormField(
                  controller: _frontController,
                  decoration: const InputDecoration(
                    labelText: 'Frente (inglês)',
                    hintText: 'Ex.: Could you walk me through this?',
                    border: OutlineInputBorder(),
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
