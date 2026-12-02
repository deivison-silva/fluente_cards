import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

/// Every playful message the app shows, in one place so the tone is easy to
/// tune.
///
/// Variants are picked with a caller-provided [seed] instead of a random
/// generator: the same moment always shows the same text (no flicker on
/// rebuilds) while different moments vary.
abstract final class FunCopy {
  static String pick(List<String> options, int seed) =>
      options[seed.abs() % options.length];

  // ── During a session ────────────────────────────────────────────────────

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

    if (lastRating == ReviewRating.again) {
      return pick(const [
        'Errar faz parte, bora! 💪',
        'Relaxa, esse volta já já 😉',
        'Tá aprendendo, é assim mesmo!',
        'Anotado! Na próxima vai 🎯',
      ], seed);
    }
    if (combo >= 3 && (combo == 3 || combo == 5 || combo % 10 == 0)) {
      return pick([
        '🔥 $combo seguidas!',
        'Combo de $combo! Tá voando 🚀',
        '$combo na sequência, que fase! 🔥',
      ], seed);
    }
    if (remaining == 1 && total >= 3) {
      return pick(const [
        'Último card, finaliza aí! 🏁',
        'Só mais um! 🏁',
      ], seed);
    }
    if (total >= 6 && done == total ~/ 2) {
      return pick(const [
        'Metade do caminho! 🚀',
        'Já foi metade, segue o baile 💃',
      ], seed);
    }
    return null;
  }

  static const String cardHint = 'Toque no card pra virar 👆';

  static String undone(int seed) => pick(const [
    'Desfeito! Pode reavaliar 😉',
    'Voltou! Segunda chance liberada 🔄',
  ], seed);

  // ── End of a session ────────────────────────────────────────────────────

  static String completionTitle({
    required int correct,
    required int again,
    required int seed,
  }) {
    final total = correct + again;
    final accuracy = total == 0 ? 1.0 : correct / total;
    if (again == 0) {
      return pick(const [
        'Gabaritou! 🏆',
        'Zero erros, que isso! 🎯',
        'Perfeito! Nem suou 😎',
      ], seed);
    }
    if (accuracy >= 0.7) {
      return pick(const [
        'Mandou bem! 🎉',
        'Show de bola! 🙌',
        'Arrasou! 🔥',
      ], seed);
    }
    return pick(const [
      'Treino pago! 💪',
      'Sessão concluída, é isso aí! 💪',
      'Cada erro é um card a menos pra errar 😉',
    ], seed);
  }

  static String reviewedCards(int count) =>
      count == 1 ? '1 card revisado' : '$count cards revisados';

  static String streakLine(int days) {
    const milestones = {
      3: '3 dias seguidos! Tá virando hábito 🔥',
      7: 'Uma semana inteira sem falhar! 🔥',
      14: 'Duas semanas seguidas! Imparável 🚀',
      30: '30 dias! Isso já é estilo de vida 🏆',
      50: '50 dias seguidos, lenda! 👑',
      100: '100 dias! Respeita 🙇',
      365: 'Um ano inteiro! Você é outro nível 🌟',
    };
    if (milestones.containsKey(days)) return milestones[days]!;
    if (days <= 1) return 'Sequência começou! Volta amanhã pra manter 🔥';
    return '🔥 $days dias seguidos';
  }

  static String goalLine({required int reviewedToday, required int goal}) {
    if (reviewedToday >= goal) return 'Meta do dia batida! 🎯';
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
  ], seed);

  static String nextCardLine(String when) =>
      'O próximo card fica pronto $when.';

  static const String emptyDeckLine =
      'Seu deck está vazio. Cria uns cards na Biblioteca! ✍️';

  /// Feedback for "Atualizar" when nothing new showed up; [attempt] changes
  /// on each tap so repeated taps visibly answer.
  static String nothingNew(int attempt) => pick(const [
    'Nada novo ainda. Paciência, jovem padawan 🧘',
    'Ainda não... os cards estão descansando 😴',
    'Nenhum card novo. Volta daqui a pouco!',
    'Tá ansioso, hein? Ainda não chegou nada 😄',
  ], attempt);

  // ── Início ──────────────────────────────────────────────────────────────

  static String greeting(String name, DateTime now) {
    final hour = now.hour;
    final period = hour < 12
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
  ], seed);

  static String allDoneHome(String? nextLabel) => nextLabel == null
      ? 'Você zerou as revisões. Aproveita o descanso 😎'
      : 'Próxima rodada $nextLabel. Aproveita o descanso 😎';

  static String goalProgress({required int reviewed, required int goal}) =>
      reviewed >= goal
      ? 'Meta batida! Você é fera 🎯'
      : 'Meta diária: $reviewed de $goal';

  // ── Notifications ───────────────────────────────────────────────────────

  static String notificationTitle(int seed) => pick(const [
    'Hora de revisar! 🧠',
    'Seus cards chegaram 📬',
    'Bora praticar? 🚀',
  ], seed);

  static String notificationBody(int dueCount, int seed) => dueCount == 1
      ? pick(const [
          '1 card te esperando. Leva 1 minutinho!',
          'Tem 1 card novinho pra você 👀',
        ], seed)
      : pick([
          '$dueCount cards prontos pra você 💪',
          '$dueCount cards na fila. Bora zerar?',
          '$dueCount cards te esperando. Partiu? 🚀',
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
