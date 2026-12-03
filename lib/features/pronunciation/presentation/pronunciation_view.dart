import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// How [english] sounds: IPA on top, a Brazilian reading below, and a "?"
/// that explains the reading. Shows nothing until the dictionary is loaded,
/// or when none of the words is in it.
class PronunciationView extends StatefulWidget {
  const PronunciationView(
    this.english, {
    super.key,
    this.textAlign = TextAlign.center,
  });

  final String english;
  final TextAlign textAlign;

  @override
  State<PronunciationView> createState() => _PronunciationViewState();
}

class _PronunciationViewState extends State<PronunciationView> {
  late final PronunciationService _service = context
      .read<PronunciationService>();
  Pronunciation? _pronunciation;

  @override
  void initState() {
    super.initState();
    _lookUp();
  }

  @override
  void didUpdateWidget(PronunciationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.english != widget.english) _lookUp();
  }

  void _lookUp() {
    final english = widget.english;
    // Cards already seen answer at once, so the flip shows it complete.
    _pronunciation = _service.cached(english);
    _service.of(english).then((result) {
      if (mounted && english == widget.english) {
        setState(() => _pronunciation = result);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pronunciation = _pronunciation;
    if (pronunciation == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final centered = widget.textAlign == TextAlign.center;
    final unknown = pronunciation.unknownWords;

    return Semantics(
      label: 'Pronúncia',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Balances the "?" button so the text stays centered.
          if (centered) const SizedBox(width: 40),
          Expanded(
            child: Column(
              crossAxisAlignment: centered
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                SelectableText(
                  '/${pronunciation.ipa}/',
                  textAlign: widget.textAlign,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  pronunciation.reading,
                  textAlign: widget.textAlign,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 0.3,
                  ),
                ),
                if (pronunciation.tips.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _SpeechTips(pronunciation.tips, centered: centered),
                ],
                if (unknown.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Sem pronúncia no dicionário: ${unknown.join(', ')}',
                    textAlign: widget.textAlign,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Como ler a pronúncia',
            visualDensity: VisualDensity.compact,
            color: theme.colorScheme.onSurfaceVariant,
            icon: const Icon(Icons.help_outline_rounded, size: 20),
            onPressed: () => showPronunciationLegend(context),
          ),
        ],
      ),
    );
  }
}

/// Explains both notations, in Portuguese.
Future<void> showPronunciationLegend(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: theme.textTheme.titleMedium),
      );
      Widget row(String symbol, String meaning) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 64,
              child: Text(
                symbol,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(child: Text(meaning, style: theme.textTheme.bodyMedium)),
          ],
        ),
      );

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          children: [
            Text('Como ler a pronúncia', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Inglês americano. Palavras curtas como "to", "a" e "the" '
              'aparecem na forma rápida, como soam no meio da frase.',
              style: theme.textTheme.bodyMedium,
            ),
            heading('Linha de cima: IPA'),
            Text(
              'O alfabeto fonético dos dicionários (Cambridge, Oxford). É a '
              'forma precisa: vale a pena aprender aos poucos.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            row('ˈ', 'vem antes da sílaba forte'),
            row('ː', 'vogal longa: /ʃiːp/ sheep × /ʃɪp/ ship'),
            row('ə', 'vogal fraca e rápida, quase engolida'),
            row('θ ð', 'língua entre os dentes: think, this'),
            heading('Linha de baixo: leitura aproximada'),
            Text(
              'Escrito como um brasileiro leria. Ajuda a começar, mas alguns '
              'sons do inglês não existem em português.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            row('MAIÚS.', 'sílaba forte: TÁI-ârd (tired)'),
            row('ii  uu', 'i e u longos: chiip (sheep) × chip (ship)'),
            row('w  y', 'como em "web" e "yes": wók (walk), yuu (you)'),
            row('â', 'som de "a" fechado e curto, como em "cama"'),
            row('âr', 'r enrolado, como o "r" do interior em "porta"'),
            row('rr', '"h" soprado, como o "rr" carioca suave: rráus (house)'),
            row('th', 'língua entre os dentes, só sopro: think'),
            row('dh', 'igual, mas vibrando a garganta: this'),
            row('ng', 'som nasal no fundo, sem pronunciar o "g": sing'),
            row('t, d', 'antes de "i" não viram "tchi"/"dji": tip, did'),
            heading('Na fala rápida'),
            Text(
              'Como a frase soa na velocidade normal, quando as palavras se '
              'juntam. É isso que faz o inglês parecer rápido demais.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            row(
              'wanna',
              'want to; também gonna (going to), lemme (let me), '
                  'couldja (could you), kinda (kind of)…',
            ),
            row(
              't → r',
              'no americano, o t entre vogais soa como o r de '
                  '"caro": water → WÓ-râr, get it → gué-rit',
            ),
          ],
        ),
      );
    },
  );
}

/// "Na fala rápida": each tip as written → as it sounds.
class _SpeechTips extends StatelessWidget {
  const _SpeechTips(this.tips, {required this.centered});

  final List<SpeechTip> tips;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          'Na fala rápida',
          style: theme.textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: centered ? WrapAlignment.center : WrapAlignment.start,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tip in tips)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${tip.written} → '),
                      TextSpan(
                        text: tip.sounds,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
