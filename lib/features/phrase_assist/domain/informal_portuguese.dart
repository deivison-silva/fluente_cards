/// One rewrite made by [InformalPortuguese.normalize], for showing the user
/// how the phrase was understood.
class TextChange {
  const TextChange(this.from, this.to);

  final String from;
  final String to;

  @override
  bool operator ==(Object other) =>
      other is TextChange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => '$from → $to';
}

/// A phrase rewritten in standard Portuguese.
class NormalizedPhrase {
  const NormalizedPhrase({
    required this.original,
    required this.text,
    required this.changes,
  });

  final String original;
  final String text;
  final List<TextChange> changes;

  bool get changed => changes.isNotEmpty;
}

/// Rewrites spoken / typed Brazilian Portuguese into the standard form that
/// on-device translation handles well ("tô" → "estou", "pra" → "para",
/// "vc" → "você", "a gente vai" → "nós vamos").
///
/// Rules match whole words only, keep the original capitalisation and the
/// text between words untouched. When a word is ambiguous ("pera" the fruit
/// or "espera"; "to" in English or "tô") it is only rewritten in a context
/// that settles it: a wrong rewrite costs more than a missed one.
abstract final class InformalPortuguese {
  static NormalizedPhrase normalize(String input) {
    final words = _wordPattern.allMatches(input).toList(growable: false);
    final out = StringBuffer();
    final changes = <TextChange>[];
    var cursor = 0;
    var i = 0;

    while (i < words.length) {
      final rewrite =
          _multiWord(input, words, i) ??
          _aGente(input, words, i) ??
          _contextual(input, words, i) ??
          _singleWord(words, i);

      if (rewrite == null) {
        i++;
        continue;
      }

      final start = words[i].start;
      final end = words[i + rewrite.consumed - 1].end;
      final from = input.substring(start, end);
      final to = _matchCase(from, rewrite.text);
      out
        ..write(input.substring(cursor, start))
        ..write(to);
      if (from != to) changes.add(TextChange(from, to));
      cursor = end;
      i += rewrite.consumed;
    }
    out.write(input.substring(cursor));

    return NormalizedPhrase(
      original: input,
      text: out.toString(),
      changes: List.unmodifiable(changes),
    );
  }

  // ── Rules ─────────────────────────────────────────────────────────────

  /// Fixed expressions, matched before single words.
  static _Rewrite? _multiWord(String input, List<RegExpMatch> words, int i) {
    for (final (pattern, replacement) in _expressions) {
      if (i + pattern.length > words.length) continue;
      var matches = true;
      for (var k = 0; k < pattern.length; k++) {
        if (_lower(words[i + k]) != pattern[k] ||
            (k > 0 && !_spaceBetween(input, words[i + k - 1], words[i + k]))) {
          matches = false;
          break;
        }
      }
      if (matches) return _Rewrite(replacement, pattern.length);
    }
    return null;
  }

  /// "a gente" + verb (3rd person singular) → "nós" + 1st person plural:
  /// "a gente vai" → "nós vamos", "a gente se vê" → "nós nos vemos".
  /// Without a recognisable verb right after (up to two adverbs/pronouns
  /// in between) it is left alone: "ele chamou a gente pra sair".
  static _Rewrite? _aGente(String input, List<RegExpMatch> words, int i) {
    if (_lower(words[i]) != 'a' ||
        i + 2 >= words.length ||
        _lower(words[i + 1]) != 'gente' ||
        !_spaceBetween(input, words[i], words[i + 1])) {
      return null;
    }

    final parts = <String>['nós'];
    var j = i + 2;
    while (j < words.length &&
        j - (i + 2) < 2 &&
        _aGenteFillers.contains(_lower(words[j])) &&
        _spaceBetween(input, words[j - 1], words[j])) {
      final filler = _lower(words[j]);
      parts.add(filler == 'se' ? 'nos' : words[j].group(0)!);
      j++;
    }
    if (j >= words.length || !_spaceBetween(input, words[j - 1], words[j])) {
      return null;
    }

    // The verb may itself be informal ("a gente tá" → "nós estamos").
    final verb = _singleWords[_lower(words[j])] ?? _lower(words[j]);
    final plural = _firstPersonPlural(verb);
    if (plural == null) return null;
    parts.add(plural);
    return _Rewrite(parts.join(' '), j - i + 1);
  }

  /// Words whose meaning depends on their neighbours.
  static _Rewrite? _contextual(String input, List<RegExpMatch> words, int i) {
    final word = _lower(words[i]);
    final next = i + 1 < words.length ? _lower(words[i + 1]) : null;

    switch (word) {
      // "to" is also English: only "tô" when a state or a gerund follows
      // ("to chegando", "to cansado").
      case 'to':
        if (next != null &&
            _spaceBetween(input, words[i], words[i + 1]) &&
            (next.endsWith('ndo') || _toPredicates.contains(next))) {
          return const _Rewrite('estou', 1);
        }
        return null;

      // "pq" opening a question is "por que"; on its own before "?",
      // "por quê"; anywhere else, "porque".
      case 'pq':
        final after = input.substring(words[i].end).trimLeft();
        if (after.startsWith('?')) return const _Rewrite('por quê', 1);
        if (_startsSentence(input, words[i]) &&
            _sentenceEndsWithQuestion(input, words[i])) {
          return const _Rewrite('por que', 1);
        }
        return const _Rewrite('porque', 1);

      // A lone "n" is "não" only before another word ("n sei").
      case 'n':
        if (next != null && _spaceBetween(input, words[i], words[i + 1])) {
          return const _Rewrite('não', 1);
        }
        return null;
    }
    return null;
  }

  static _Rewrite? _singleWord(List<RegExpMatch> words, int i) {
    final replacement = _singleWords[_lower(words[i])];
    return replacement == null ? null : _Rewrite(replacement, 1);
  }

  /// 1st person plural of a 3rd person singular verb, or null when unsure.
  static String? _firstPersonPlural(String verb) {
    final known = _aGenteVerbs[verb];
    if (known != null) return known;
    // Regular preterite: -ar "chegou" → "chegamos", -er "perdeu" →
    // "perdemos", -ir "decidiu" → "decidimos". Short words ("meu", "sou")
    // are not verbs of this kind.
    if (verb.length < 5) return null;
    if (verb.endsWith('ou')) return '${verb.substring(0, verb.length - 2)}amos';
    if (verb.endsWith('eu')) return '${verb.substring(0, verb.length - 2)}emos';
    if (verb.endsWith('iu')) return '${verb.substring(0, verb.length - 2)}imos';
    return null;
  }

  // ── Helpers ───────────────────────────────────────────────────────────

  static final _wordPattern = RegExp(
    r"[\p{L}\p{N}]+(?:[-'][\p{L}\p{N}]+)*",
    unicode: true,
  );

  static String _lower(RegExpMatch word) => word.group(0)!.toLowerCase();

  /// Only spaces between two words: an expression can't span a comma.
  static bool _spaceBetween(String input, RegExpMatch a, RegExpMatch b) =>
      input.substring(a.end, b.start).trim().isEmpty && a.end < b.start;

  static bool _startsSentence(String input, RegExpMatch word) {
    final before = input.substring(0, word.start).trimRight();
    return before.isEmpty ||
        before.endsWith('.') ||
        before.endsWith('!') ||
        before.endsWith('?') ||
        before.endsWith('¿');
  }

  static bool _sentenceEndsWithQuestion(String input, RegExpMatch word) {
    final rest = input.substring(word.end);
    final end = RegExp(r'[.!?]').firstMatch(rest);
    return end != null && end.group(0) == '?';
  }

  /// "Tô" → "Estou", "TÔ" → "ESTOU", "tô" → "estou".
  static String _matchCase(String from, String to) {
    final letters = from.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');
    if (letters.length > 1 && letters == letters.toUpperCase()) {
      return to.toUpperCase();
    }
    final first = from.substring(0, 1);
    if (first != first.toLowerCase()) {
      return to.substring(0, 1).toUpperCase() + to.substring(1);
    }
    return to;
  }

  // ── Vocabulary ────────────────────────────────────────────────────────

  /// Unambiguous informal spellings, abbreviations and missing accents.
  static const _singleWords = <String, String>{
    // estar
    'tô': 'estou', 'tá': 'está', 'ta': 'está', 'tava': 'estava',
    'tavam': 'estavam', 'tamo': 'estamos', 'tamos': 'estamos',
    'tavamos': 'estávamos', 'távamos': 'estávamos',
    // para + article
    'pra': 'para', 'pras': 'para as', 'pro': 'para o', 'pros': 'para os',
    'prum': 'para um', 'pruma': 'para uma', 'pruns': 'para uns',
    'prumas': 'para umas', 'praquele': 'para aquele',
    'praquela': 'para aquela', 'praqui': 'para cá', 'pralá': 'para lá',
    // você
    'cê': 'você', 'cês': 'vocês', 'ocê': 'você', 'vc': 'você',
    'vcs': 'vocês', 'voce': 'você', 'voces': 'vocês',
    // colloquial
    'né': 'não é', 'cadê': 'onde está', 'kd': 'onde está',
    'bora': 'vamos', 'vamo': 'vamos', 'peraí': 'espere aí',
    'peraai': 'espere aí', 'naum': 'não', 'nao': 'não', 'ñ': 'não',
    'eh': 'é', 'entao': 'então', 'amanha': 'amanhã', 'tambem': 'também',
    'aki': 'aqui', 'axo': 'acho', 'oq': 'o que', 'oque': 'o que',
    // abbreviations
    'tb': 'também', 'tbm': 'também', 'tmb': 'também', 'q': 'que',
    'qdo': 'quando', 'qnd': 'quando', 'qndo': 'quando', 'qto': 'quanto',
    'qq': 'qualquer', 'hj': 'hoje', 'agr': 'agora', 'dps': 'depois',
    'mt': 'muito', 'mto': 'muito', 'mta': 'muita', 'mts': 'muitos',
    'mtos': 'muitos', 'mtas': 'muitas', 'td': 'tudo', 'tds': 'todos',
    'msm': 'mesmo', 'blz': 'beleza', 'obg': 'obrigado', 'obgd': 'obrigado',
    'vlw': 'valeu', 'cmg': 'comigo', 'ctg': 'contigo', 'ngm': 'ninguém',
    'vdd': 'verdade', 'msg': 'mensagem', 'msgs': 'mensagens',
    'pfv': 'por favor', 'pfvr': 'por favor', 'pf': 'por favor',
    'sdds': 'saudades', 'tlvz': 'talvez', 'tvz': 'talvez',
  };

  /// Expressions made of several words (lower case, spaces only between).
  static const _expressions = <(List<String>, String)>[
    (['tamo', 'junto'], 'estamos juntos'),
    (['pera', 'aí'], 'espere aí'),
    (['pera', 'ai'], 'espere aí'),
    (['pera', 'um', 'pouco'], 'espere um pouco'),
    (['pera', 'só'], 'espere só'),
    (['peraí', 'um', 'pouco'], 'espere um pouco'),
  ];

  /// What may sit between "a gente" and its verb.
  static const _aGenteFillers = {
    'se',
    'não',
    'já',
    'também',
    'sempre',
    'nunca',
    'só',
    'ainda',
    'nem',
    'até',
    'logo',
  };

  /// States after which "to" means "tô" ("to cansado", "to aqui").
  static const _toPredicates = {
    'bem',
    'mal',
    'aqui',
    'lá',
    'la',
    'com',
    'sem',
    'em',
    'no',
    'na',
    'pronto',
    'pronta',
    'cansado',
    'cansada',
    'ocupado',
    'ocupada',
    'atrasado',
    'atrasada',
    'livre',
    'feliz',
    'triste',
    'preocupado',
    'preocupada',
    'animado',
    'animada',
    'perdido',
    'perdida',
    'sozinho',
    'sozinha',
    'precisando',
    'de',
    'muito',
    'meio',
    'super',
    'quase',
    'sempre',
    'ainda',
    'só',
    'tentando',
  };

  /// Irregular or present-tense verbs after "a gente".
  static const _aGenteVerbs = <String, String>{
    'vai': 'vamos',
    'foi': 'fomos',
    'ia': 'íamos',
    'tem': 'temos',
    'tinha': 'tínhamos',
    'teve': 'tivemos',
    'pode': 'podemos',
    'podia': 'podíamos',
    'pôde': 'pudemos',
    'precisa': 'precisamos',
    'precisava': 'precisávamos',
    'está': 'estamos',
    'estava': 'estávamos',
    'esteve': 'estivemos',
    'é': 'somos',
    'era': 'éramos',
    'faz': 'fazemos',
    'fez': 'fizemos',
    'fazia': 'fazíamos',
    'quer': 'queremos',
    'queria': 'queríamos',
    'quis': 'quisemos',
    'sabe': 'sabemos',
    'sabia': 'sabíamos',
    'soube': 'soubemos',
    'acha': 'achamos',
    'achava': 'achávamos',
    'deve': 'devemos',
    'devia': 'devíamos',
    'consegue': 'conseguimos',
    'vê': 'vemos',
    'viu': 'vimos',
    'via': 'víamos',
    'dá': 'damos',
    'deu': 'demos',
    'diz': 'dizemos',
    'disse': 'dissemos',
    'põe': 'pomos',
    'pôs': 'pusemos',
    'vem': 'vimos',
    'veio': 'viemos',
    'traz': 'trazemos',
    'trouxe': 'trouxemos',
    'sai': 'saímos',
    'saiu': 'saímos',
    'fala': 'falamos',
    'fica': 'ficamos',
    'chega': 'chegamos',
    'começa': 'começamos',
    'termina': 'terminamos',
    'marca': 'marcamos',
    'combina': 'combinamos',
    'conversa': 'conversamos',
    'usa': 'usamos',
    'trabalha': 'trabalhamos',
    'precisaria': 'precisaríamos',
    'poderia': 'poderíamos',
    'deveria': 'deveríamos',
    'gosta': 'gostamos',
    'adora': 'adoramos',
    'manda': 'mandamos',
    'liga': 'ligamos',
    'espera': 'esperamos',
    'resolve': 'resolvemos',
    'entende': 'entendemos',
    'aprende': 'aprendemos',
    'faria': 'faríamos',
    'iria': 'iríamos',
    'teria': 'teríamos',
    'seria': 'seríamos',
    'estaria': 'estaríamos',
  };
}

class _Rewrite {
  const _Rewrite(this.text, this.consumed);

  final String text;

  /// How many words of the input it replaces.
  final int consumed;
}
