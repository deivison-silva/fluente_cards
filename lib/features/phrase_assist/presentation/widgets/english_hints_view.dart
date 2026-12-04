import 'package:fluent_cards/features/phrase_assist/domain/english_hints.dart';
import 'package:flutter/material.dart';

/// Grammar slips found in [english] (see [englishHints]); nothing when the
/// phrase looks fine.
class EnglishHintsView extends StatelessWidget {
  const EnglishHintsView(this.english, {super.key});

  final String english;

  @override
  Widget build(BuildContext context) {
    final hints = englishHints(english);
    if (hints.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.spellcheck_rounded, size: 20, color: scheme.tertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Confira a gramática',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final hint in hints)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      hint.message,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
