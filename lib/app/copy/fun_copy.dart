import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

/// Every playful message the app shows, in one place so the tone is easy to
/// tune.
///
/// Variants are picked with a caller-provided seed instead of a random
/// generator: the same moment always shows the same text (no flicker on
/// rebuilds) while different moments vary. New variants go at the end of a
/// list so existing picks don't shift.
abstract final class FunCopy {
  static String pick(List<String> options, int seed) =>
      options[seed.abs() % options.length];

  // ── During a session ────────────────────────────────────────────────────

  static const List<String> missCheers = [
    'Errar faz parte, bora! 💪',
    'Relaxa, esse volta já já 😉',
    'Tá aprendendo, é assim mesmo!',
    'Anotado! Na próxima vai 🎯',
    'Quem nunca? Segue o jogo 🎮',
    'Esse aí vai grudar, confia 🧲',
    'Errou? Ótimo, agora vai lembrar 🧠',
    'De boa, o próximo é seu 😎',
  ];

  static List<String> comboCheers(int combo) => [
    '🔥 $combo seguidas!',
    'Combo de $combo! Tá voando 🚀',
    '$combo na sequência, que fase! 🔥',
    '$combo de $combo, tá on fire! 🔥',
    'Ninguém te para: $combo seguidas ⚡',
    'Modo turbo: $combo acertos 🏎️',
  ];

  static const List<String> lastCardCheers = [
    'Último card, finaliza aí! 🏁',
    'Só mais um! 🏁',
    'Reta final, bora fechar! 🏁',
    'Último! Capricha 😉',
    'Falta só esse pra zerar 🙌',
    'Fecha com chave de ouro ✨',
  ];

  static const List<String> halfwayCheers = [
    'Metade do caminho! 🚀',
    'Já foi metade, segue o baile 💃',
    'Metade feita, tá indo bem! 👏',
    'Meio caminho andado 🛣️',
    'Passou da metade, agora é descida 🎢',
    'Metade! O resto é moleza 😎',
  ];

  /// Short cheer for the moment the user lands on the next card, or `null`
  /// when nothing special happened.
  static String? sessionCheer({
    required int done,
    required int total,
    required int combo,
    required ReviewRating? lastRating,
  }) {
    if (done == 0 || lastRating == null) return null;
    final seed = done * 7 + combo;
    final remaining = total - done;

    if (lastRating == ReviewRating.again) return pick(missCheers, seed);
    if (combo >= 3 && (combo == 3 || combo == 5 || combo % 10 == 0)) {
      return pick(comboCheers(combo), seed);
    }
    if (remaining == 1 && total >= 3) return pick(lastCardCheers, seed);
    if (total >= 6 && done == total ~/ 2) return pick(halfwayCheers, seed);
    return null;
  }

  static const String cardHint = 'Toque no card pra virar 👆';

  static String undone(int seed) => pick(const [
    'Desfeito! Pode reavaliar 😉',
    'Voltou! Segunda chance liberada 🔄',
    'Rebobinado! Avalia de novo ⏪',
    'Ctrl+Z aplicado 😄',
    'Pronto, como se nada tivesse acontecido 🤫',
    'Desfeito! Sem julgamentos 😇',
  ], seed);

  // ── End of a session ────────────────────────────────────────────────────

  static const List<String> perfectTitles = [
    'Gabaritou! 🏆',
    'Zero erros, que isso! 🎯',
    'Perfeito! Nem suou 😎',
    'Cem por cento! 💯',
    'Impecável! Tá dominando 👑',
    'Nenhum erro? Lenda! 🌟',
    'Tirou de letra! ✍️',
  ];

  static const List<String> goodTitles = [
    'Mandou bem! 🎉',
    'Show de bola! 🙌',
    'Arrasou! 🔥',
    'Que sessão, hein! 👏',
    'Tá ficando craque! 🧠',
    'Mandou ver! 💥',
    'Bonito de ver! 🤩',
  ];

  static const List<String> effortTitles = [
    'Treino pago! 💪',
    'Sessão concluída, é isso aí! 💪',
    'Cada erro é um card a menos pra errar 😉',
    'Hoje foi puxado, mas você foi até o fim! 🏋️',
    'Persistência é tudo! 🐢🏁',
    'Errou, aprendeu, evoluiu 📈',
    'O importante é não parar 🚶',
  ];

  static String completionTitle({
    required int correct,
    required int again,
    required int seed,
  }) {
    final total = correct + again;
    final accuracy = total == 0 ? 1.0 : correct / total;
    if (again == 0) return pick(perfectTitles, seed);
    if (accuracy >= 0.7) return pick(goodTitles, seed);
    return pick(effortTitles, seed);
  }

  static String reviewedCards(int count) =>
      count == 1 ? '1 card revisado' : '$count cards revisados';

  static String streakLine(int days) {
    const milestones = {
      3: '3 dias seguidos! Tá virando hábito 🔥',
      7: 'Uma semana inteira sem falhar! 🔥',
      14: 'Duas semanas seguidas! Imparável 🚀',
      21: '21 dias! Dizem que é o tempo de criar um hábito 😉',
      30: '30 dias! Isso já é estilo de vida 🏆',
      50: '50 dias seguidos, lenda! 👑',
      100: '100 dias! Respeita 🙇',
      200: '200 dias! Tá de brincadeira? 🤯',
      365: 'Um ano inteiro! Você é outro nível 🌟',
    };
    if (milestones.containsKey(days)) return milestones[days]!;
    if (days <= 1) return 'Sequência começou! Volta amanhã pra manter 🔥';
    return pick([
      '🔥 $days dias seguidos',
      '🔥 $days dias sem falhar',
      '🔥 Sequência de $days dias, segue firme!',
      '🔥 $days dias na conta, não para!',
    ], days);
  }

  static String goalLine({required int reviewedToday, required int goal}) {
    if (reviewedToday >= goal) {
      return pick(const [
        'Meta do dia batida! 🎯',
        'Meta batida! Pode comemorar 🥳',
        'Meta do dia: check ✅',
        'Meta cumprida, missão dada é missão cumprida 🫡',
      ], reviewedToday);
    }
    final missing = goal - reviewedToday;
    return missing == 1
        ? 'Falta 1 card pra meta de hoje 👀'
        : 'Faltam $missing cards pra meta de hoje 👀';
  }

  // ── Nothing to review ───────────────────────────────────────────────────

  static String emptyTitle(int seed) => pick(const [
    'Tudo em dia! 😎',
    'Zerou tudo! 🙌',
    'Nada pendente, pode relaxar ☕',
    'Fila vazia, missão cumprida 🫡',
    'Tá tudo em ordem por aqui ✨',
    'Nada pra hoje... por enquanto 😏',
    'Folguinha merecida 🏖️',
  ], seed);

  static String nextCardLine(String when) =>
      'O próximo card fica pronto $when.';

  static const String emptyDeckLine =
      'Seu deck está vazio. Cria uns cards na Biblioteca! ✍️';

  static const List<String> nothingNewLines = [
    'Nada novo ainda. Paciência, jovem padawan 🧘',
    'Ainda não... os cards estão descansando 😴',
    'Nenhum card novo. Volta daqui a pouco!',
    'Tá ansioso, hein? Ainda não chegou nada 😄',
    'Os cards ainda estão no forno 🍞',
    'Nada ainda. Que tal um café enquanto isso? ☕',
    'Apertar mais forte não ajuda, viu? 😂',
    'Calma! Eles chegam sozinhos, prometo 🤞',
  ];

  /// Feedback for "Atualizar" when nothing new showed up; [attempt] changes
  /// on each tap so repeated taps visibly answer.
  static String nothingNew(int attempt) => pick(nothingNewLines, attempt);

  // ── Início ──────────────────────────────────────────────────────────────

  static String greeting(String name, DateTime now) {
    final hour = now.hour;
    final period = hour < 5
        ? 'Boa madrugada'
        : hour < 12
        ? 'Bom dia'
        : hour < 18
        ? 'Boa tarde'
        : 'Boa noite';
    return '$period, $name! 👋';
  }

  static String dueNudge(int seed) => pick(const [
    'Bora treinar uns minutinhos? 🚀',
    'Seu cérebro agradece 🧠',
    'Partiu revisar? Leva poucos minutos ⏱️',
    'Os cards tão te esperando 👀',
    'Cinco minutinhos e tá feito 💪',
    'Bora manter a sequência viva? 🔥',
    'Seu inglês vai agradecer 🇬🇧',
    'Hora de dar aquele gás 🚀',
  ], seed);

  static String allDoneHome(String? nextLabel, int seed) {
    final rest = pick(const [
      'Aproveita o descanso 😎',
      'Vai lá tomar um café ☕',
      'Curte a folga 🏖️',
      'Seu cérebro tá processando tudo 🧠',
      'Missão cumprida por agora 🫡',
      'Relaxa que eles voltam 😉',
    ], seed);
    return nextLabel == null
        ? 'Você zerou as revisões. $rest'
        : 'Próxima rodada $nextLabel. $rest';
  }

  static String goalProgress({required int reviewed, required int goal}) =>
      reviewed >= goal
      ? pick(const [
          'Meta batida! Você é fera 🎯',
          'Meta do dia no bolso 🎯',
          'Meta batida! Daqui pra frente é bônus ✨',
        ], reviewed)
      : 'Meta diária: $reviewed de $goal';

  // ── Notifications ───────────────────────────────────────────────────────

  static String notificationTitle(int seed) => pick(const [
    'Hora de revisar! 🧠',
    'Seus cards chegaram 📬',
    'Bora praticar? 🚀',
    'Psiu, tem card novo 👀',
    'Seu cérebro chamou 🧠📞',
    'Pausa pro inglês? ☕',
  ], seed);

  static String notificationBody(int dueCount, int seed) => dueCount == 1
      ? pick(const [
          '1 card te esperando. Leva 1 minutinho!',
          'Tem 1 card novinho pra você 👀',
          'Só 1 card. Rapidinho, bora? ⚡',
          '1 card pronto. Mantém a sequência viva 🔥',
        ], seed)
      : pick([
          '$dueCount cards prontos pra você 💪',
          '$dueCount cards na fila. Bora zerar?',
          '$dueCount cards te esperando. Partiu? 🚀',
          '$dueCount cards fresquinhos saindo do forno 🍞',
          'Tem $dueCount cards querendo sua atenção 👀',
          '$dueCount cards, poucos minutos. Bora? ⏱️',
        ], seed);
}

/// "em 10 min", "hoje às 14:30", "amanhã às 09:00", "em 3 dias (05/12)".
String formatUntil(DateTime at, DateTime now) {
  final diff = at.difference(now);
  if (diff.inMinutes < 1) return 'em instantes';
  if (diff.inMinutes < 60) return 'em ${diff.inMinutes} min';

  String two(int n) => n.toString().padLeft(2, '0');
  final time = '${two(at.hour)}:${two(at.minute)}';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

  if (days == 0) return 'hoje às $time';
  if (days == 1) return 'amanhã às $time';
  return 'em $days dias (${two(at.day)}/${two(at.month)})';
}
