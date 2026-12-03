import 'package:fluent_cards/features/phrase_assist/domain/informal_portuguese.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String norm(String input) => InformalPortuguese.normalize(input).text;

  group('informal spellings', () {
    final cases = {
      'tô de boa': 'estou de boa',
      'Tô chegando!': 'Estou chegando!',
      'tá tudo certo': 'está tudo certo',
      'ta pronto': 'está pronto',
      'eu tava em reunião': 'eu estava em reunião',
      'tamo junto': 'estamos juntos',
      'manda pra mim': 'manda para mim',
      'leva pro escritório': 'leva para o escritório',
      'vou prum café': 'vou para um café',
      'cê viu?': 'você viu?',
      'vc pode me ligar': 'você pode me ligar',
      'isso é bom, né?': 'isso é bom, não é?',
      'cadê o relatório?': 'onde está o relatório?',
      'bora almoçar': 'vamos almoçar',
      'peraí': 'espere aí',
      'pera aí, já volto': 'espere aí, já volto',
      'nao sei': 'não sei',
      'n sei': 'não sei',
    };
    cases.forEach((input, expected) {
      test('"$input" → "$expected"', () => expect(norm(input), expected));
    });
  });

  group('abbreviations', () {
    final cases = {
      'hj tbm tem reunião': 'hoje também tem reunião',
      'blz, obg!': 'beleza, obrigado!',
      'msm assim q dá': 'mesmo assim que dá',
      'mto obg pela msg': 'muito obrigado pela mensagem',
      'pfv me avisa qdo chegar': 'por favor me avisa quando chegar',
      'oq vc acha?': 'o que você acha?',
    };
    cases.forEach((input, expected) {
      test('"$input" → "$expected"', () => expect(norm(input), expected));
    });
  });

  group('"pq" by context', () {
    test('opening a question: "por que"', () {
      expect(norm('pq vc saiu cedo?'), 'por que você saiu cedo?');
    });
    test('alone before "?": "por quê"', () {
      expect(norm('Ele saiu. Pq?'), 'Ele saiu. Por quê?');
    });
    test('explaining: "porque"', () {
      expect(
        norm('saí cedo pq tava cansado'),
        'saí cedo porque estava cansado',
      );
    });
    test('mid-sentence in a question is still "porque"', () {
      expect(norm('vc saiu pq quis?'), 'você saiu porque quis?');
    });
  });

  group('"a gente" + verb → "nós"', () {
    final cases = {
      'a gente vai chegar atrasado': 'nós vamos chegar atrasado',
      'A gente tem uma call': 'Nós temos uma call',
      'a gente se vê amanhã': 'nós nos vemos amanhã',
      'a gente não pode esperar': 'nós não podemos esperar',
      'a gente já combinou isso': 'nós já combinamos isso',
      'a gente tá atrasado': 'nós estamos atrasado',
      'a gente perdeu o prazo': 'nós perdemos o prazo',
      'a gente decidiu adiar': 'nós decidimos adiar',
      'a gente saiu cedo': 'nós saímos cedo',
    };
    cases.forEach((input, expected) {
      test('"$input" → "$expected"', () => expect(norm(input), expected));
    });
  });

  group('left alone when unsure', () {
    final unchanged = [
      // "a gente" as object, or no known verb after it.
      'ele chamou a gente para sair',
      'para a gente',
      'a gente',
      'a gente, sinceramente, vai',
      // "to" is English unless a state or gerund follows.
      'I want to go home',
      'from 9 to 5',
      // "pera" alone may be the fruit; "num" may be "em um".
      'comprei uma pera',
      'num minuto',
      // Standard Portuguese stays as it is.
      'Estou pronto para a reunião.',
      'Você pode me enviar o arquivo?',
      'Esta tarefa está atrasada.',
      // Words that merely contain a rule ("pra" in "praia", "q" in "que").
      'vamos à praia que é perto',
    ];
    for (final input in unchanged) {
      test('"$input"', () {
        final result = InformalPortuguese.normalize(input);
        expect(result.text, input);
        expect(result.changed, isFalse);
      });
    }

    test('expressions never span punctuation', () {
      // "tamo" alone is still rewritten; "junto" is not pluralised.
      expect(norm('tamo, junto'), 'estamos, junto');
    });

    test('"to" followed by a state or a gerund is "tô"', () {
      expect(norm('to cansado'), 'estou cansado');
      expect(norm('to indo'), 'estou indo');
    });
  });

  group('form', () {
    test('capitalisation follows the original word', () {
      expect(norm('Vc viu?'), 'Você viu?');
      expect(norm('TÔ CHEGANDO'), 'ESTOU CHEGANDO');
    });

    test('spacing and punctuation between words are kept', () {
      expect(norm('  tô   aqui ,  vc?  '), '  estou   aqui ,  você?  ');
    });

    test('changes list what was rewritten, in order', () {
      final result = InformalPortuguese.normalize('Tô indo pra casa, vc vem?');
      expect(result.changes, const [
        TextChange('Tô', 'Estou'),
        TextChange('pra', 'para'),
        TextChange('vc', 'você'),
      ]);
      expect(result.original, 'Tô indo pra casa, vc vem?');
    });

    test('empty and punctuation-only input', () {
      expect(norm(''), '');
      expect(norm('?!'), '?!');
    });
  });
}
