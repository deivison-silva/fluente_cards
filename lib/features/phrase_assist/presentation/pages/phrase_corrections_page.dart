import 'dart:developer';

import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The phrases the user taught the app: see, fix or forget them.
class PhraseCorrectionsPage extends StatefulWidget {
  const PhraseCorrectionsPage({super.key});

  @override
  State<PhraseCorrectionsPage> createState() => _PhraseCorrectionsPageState();
}

class _PhraseCorrectionsPageState extends State<PhraseCorrectionsPage> {
  late final PhraseAssistant _assistant = context.read<PhraseAssistant>();
  List<PhraseCorrection>? _corrections;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final corrections = await _assistant.memory.all();
      if (mounted) setState(() => _corrections = corrections);
    } catch (error) {
      log('FluentCards: failed to load corrections', error: error);
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _edit(PhraseCorrection correction) async {
    final english = await showDialog<String>(
      context: context,
      builder: (_) => _EditCorrectionDialog(correction: correction),
    );
    if (english == null || !mounted) return;
    await _assistant.edit(correction, english);
    await _load();
  }

  Future<void> _forget(PhraseCorrection correction) async {
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.lightImpact();
    await _assistant.forget(correction);
    await _load();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Correção apagada.'),
          duration: const Duration(seconds: 5),
          // With an action, snackbars otherwise stay until dismissed.
          persist: false,
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () async {
              await _assistant.restore(correction);
              if (mounted) await _load();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final corrections = _corrections;
    return Scaffold(
      appBar: AppBar(title: const Text('Minhas correções')),
      body: SafeArea(
        child: switch ((corrections, _failed)) {
          (_, true) => const _Message(
            icon: Icons.error_outline_rounded,
            text: 'Não foi possível carregar suas correções.',
          ),
          (null, _) => const Center(child: CircularProgressIndicator()),
          (final list?, _) when list.isEmpty => const _Message(
            icon: Icons.school_outlined,
            text:
                'Nenhuma correção ainda.\n\nQuando uma tradução sair literal '
                'demais, corrija a frente antes de salvar o card: o app '
                'guarda a sua versão e usa da próxima vez.',
          ),
          (final list?, _) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _CorrectionTile(
              correction: list[index],
              onEdit: () => _edit(list[index]),
              onForget: () => _forget(list[index]),
            ),
          ),
        },
      ),
    );
  }
}

class _CorrectionTile extends StatelessWidget {
  const _CorrectionTile({
    required this.correction,
    required this.onEdit,
    required this.onForget,
  });

  final PhraseCorrection correction;
  final VoidCallback onEdit;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final machine = correction.machineEnglish;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      correction.portuguese,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      correction.english,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (machine != null && machine != correction.english) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Tradução automática: $machine',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Apagar correção',
                onPressed: onForget,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditCorrectionDialog extends StatefulWidget {
  const _EditCorrectionDialog({required this.correction});

  final PhraseCorrection correction;

  @override
  State<_EditCorrectionDialog> createState() => _EditCorrectionDialogState();
}

class _EditCorrectionDialogState extends State<_EditCorrectionDialog> {
  late final _controller = TextEditingController(
    text: widget.correction.english,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_controller.text.trim().isEmpty) return;
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar correção'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('“${widget.correction.portuguese}”'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            minLines: 1,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(
              labelText: 'Em inglês',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Salvar')),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
