import 'dart:convert';

import 'package:fluent_cards/features/backup/presentation/cubit/auto_backup_cubit.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Copies a backup of the whole deck (with review history) to the clipboard.
Future<void> exportDeckToClipboard(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final json = await context.read<CardsLibraryCubit>().exportDeckJson();
  if (json == null) return;

  // The backup grows with the review history; show its size so a clipboard
  // failure on a large backup is not a surprise.
  final sizeKb = (utf8.encode(json).length / 1024).ceil();
  try {
    await Clipboard.setData(ClipboardData(text: json));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Backup copiado ($sizeKb KB). Cole em um lugar seguro, '
          'como uma nota ou um e-mail para você.',
        ),
      ),
    );
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text('Não foi possível copiar o backup ($sizeKb KB).')),
    );
  }
}

/// Asks for a backup (pasted or from the clipboard) and imports it.
Future<void> importDeckFromDialog(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final cubit = context.read<CardsLibraryCubit>();
  final rawJson = await showDialog<String>(
    context: context,
    builder: (_) => const ImportDeckDialog(),
  );
  if (rawJson == null) return;
  if (rawJson.trim().isEmpty) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Nada para importar.')),
    );
    return;
  }

  final result = await cubit.importDeckJson(rawJson);
  if (result == null) return;

  final cardsText = result.cards == 1
      ? '1 card importado'
      : '${result.cards} cards importados';
  final reviewsText = switch (result.reviews) {
    0 => '',
    1 => ' e 1 revisão adicionada ao histórico',
    final count => ' e $count revisões adicionadas ao histórico',
  };
  final correctionsText = switch (result.corrections) {
    0 => '',
    1 => ' 1 correção de tradução restaurada.',
    final count => ' $count correções de tradução restauradas.',
  };
  messenger.showSnackBar(
    SnackBar(content: Text('$cardsText$reviewsText.$correctionsText')),
  );
}

/// Pastes a backup into the field, or imports it straight from the clipboard.
///
/// Owns its [TextEditingController] and disposes it in [State.dispose], which
/// runs only after the dialog's exit animation; disposing it as soon as
/// `showDialog` returns breaks the still-mounted, focused text field.
class ImportDeckDialog extends StatefulWidget {
  const ImportDeckDialog({super.key});

  @override
  State<ImportDeckDialog> createState() => ImportDeckDialogState();
}

class ImportDeckDialogState extends State<ImportDeckDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A backup file (e.g. from the automatic backup folder).
  Future<void> _importFromFile() async {
    final backup = context.read<AutoBackupCubit?>();
    if (backup == null) return;
    final String? text;
    try {
      text = await backup.pickBackupFile();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não consegui ler esse arquivo.')),
      );
      return;
    }
    if (!mounted || text == null) return;
    Navigator.of(context).pop(text);
  }

  Future<void> _importFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    // Goes straight to the import: a large backup is never laid out in the
    // text field.
    Navigator.of(context).pop(data?.text ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Restaurar backup'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (context.read<AutoBackupCubit?>() != null) ...[
            FilledButton.icon(
              onPressed: _importFromFile,
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('Escolher arquivo'),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton.tonalIcon(
            onPressed: _importFromClipboard,
            icon: const Icon(Icons.content_paste_rounded),
            label: const Text('Colar e importar'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Ou cole aqui o JSON exportado...',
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
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Importar'),
        ),
      ],
    );
  }
}
