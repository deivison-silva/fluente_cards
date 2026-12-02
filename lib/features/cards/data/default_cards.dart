import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

/// How many starter cards become due per day, so a fresh install does not
/// start with one huge session.
const int starterCardsPerDay = 10;

/// Starter deck seeded on first launch (in-memory repo and SQLite).
/// Real-world workplace phrases in English with Portuguese translations,
/// released in batches of [starterCardsPerDay] (the first batch is due now).
List<Flashcard> defaultCards(DateTime now) {
  return [
    for (var i = 0; i < _starterPhrases.length; i++)
      Flashcard(
        id: '${i + 1}',
        front: _starterPhrases[i].front,
        back: _starterPhrases[i].back,
        tag: _starterPhrases[i].tag,
        nextReviewAt: DateTime(
          now.year,
          now.month,
          now.day + i ~/ starterCardsPerDay,
          now.hour,
          now.minute,
          now.second,
          now.millisecond,
        ),
      ),
  ];
}

typedef _Phrase = ({String tag, String front, String back});

const List<_Phrase> _starterPhrases = [
  (
    tag: 'Reunião',
    front: 'Could you walk me through how this endpoint works?',
    back: 'Você poderia me explicar passo a passo como esse endpoint funciona?',
  ),
  (
    tag: 'Trabalho',
    front: 'I need to follow through on this task before Friday.',
    back: 'Preciso levar essa tarefa até o fim antes de sexta-feira.',
  ),
  (
    tag: 'Tech',
    front: 'We ran into a crash in production right after the release.',
    back: 'Encontramos um crash em produção logo após o lançamento.',
  ),
  (
    tag: 'E-mail',
    front: 'I\'m writing to follow up on my previous email.',
    back: 'Estou escrevendo para dar seguimento ao meu e-mail anterior.',
  ),
  (
    tag: 'Dia a dia',
    front: 'I\'m looking forward to the weekend.',
    back: 'Estou ansioso pelo fim de semana.',
  ),
  (
    tag: 'Reunião',
    front: 'Let\'s circle back to this after the demo.',
    back: 'Vamos retomar esse assunto depois da demo.',
  ),
  (
    tag: 'Trabalho',
    front: 'I\'m swamped this week, can we push it to Monday?',
    back: 'Estou atolado esta semana, podemos empurrar para segunda?',
  ),
  (
    tag: 'Tech',
    front: 'The build is failing because of a missing dependency.',
    back: 'O build está falhando por causa de uma dependência ausente.',
  ),
  (
    tag: 'E-mail',
    front: 'Please find the report attached.',
    back: 'Segue o relatório em anexo.',
  ),
  (
    tag: 'Dia a dia',
    front: 'Do you mind if I open the window?',
    back: 'Você se importa se eu abrir a janela?',
  ),
  (
    tag: 'Reunião',
    front: 'Sorry, could you repeat that? The connection dropped.',
    back: 'Desculpe, pode repetir? A conexão caiu.',
  ),
  (
    tag: 'Trabalho',
    front: 'Let me know if you need a hand with that.',
    back: 'Me avise se precisar de uma ajuda com isso.',
  ),
  (
    tag: 'Tech',
    front: 'Can you take a look at my pull request?',
    back: 'Você pode dar uma olhada no meu pull request?',
  ),
  (
    tag: 'E-mail',
    front: 'Thanks in advance for your help.',
    back: 'Agradeço desde já pela ajuda.',
  ),
  (
    tag: 'Dia a dia',
    front: 'I couldn\'t make it because I got stuck in traffic.',
    back: 'Não consegui chegar porque fiquei preso no trânsito.',
  ),
  (
    tag: 'Reunião',
    front: 'I\'d like to add something to what Ana said.',
    back: 'Gostaria de acrescentar algo ao que a Ana disse.',
  ),
  (
    tag: 'Trabalho',
    front: 'I\'ll keep you in the loop.',
    back: 'Vou manter você informado.',
  ),
  (
    tag: 'Tech',
    front: 'I\'ll roll back the change until we find the root cause.',
    back: 'Vou reverter a mudança até encontrarmos a causa raiz.',
  ),
  (
    tag: 'E-mail',
    front: 'I look forward to hearing from you.',
    back: 'Aguardo o seu retorno.',
  ),
  (
    tag: 'Dia a dia',
    front: 'Let\'s grab a coffee and catch up.',
    back: 'Vamos tomar um café e colocar o papo em dia.',
  ),
  (
    tag: 'Reunião',
    front: 'Can everyone see my screen?',
    back: 'Todos conseguem ver minha tela?',
  ),
  (
    tag: 'Trabalho',
    front: 'That\'s out of scope for this sprint.',
    back: 'Isso está fora do escopo desta sprint.',
  ),
  (
    tag: 'Tech',
    front: 'This function has a side effect that is easy to miss.',
    back: 'Essa função tem um efeito colateral fácil de passar despercebido.',
  ),
  (
    tag: 'E-mail',
    front: 'Apologies for the delayed response.',
    back: 'Peço desculpas pela demora na resposta.',
  ),
  (
    tag: 'Dia a dia',
    front: 'I\'m not sure I follow. What do you mean?',
    back: 'Não tenho certeza se entendi. O que você quer dizer?',
  ),
  (
    tag: 'Reunião',
    front: 'Let\'s take this offline.',
    back: 'Vamos tratar disso fora da reunião.',
  ),
  (
    tag: 'Trabalho',
    front: 'We\'re on track to deliver by the end of the month.',
    back: 'Estamos no caminho certo para entregar até o fim do mês.',
  ),
  (
    tag: 'Tech',
    front: 'We should add tests before refactoring this module.',
    back: 'Devemos adicionar testes antes de refatorar este módulo.',
  ),
  (
    tag: 'E-mail',
    front: 'Just a gentle reminder about the deadline.',
    back: 'Apenas um lembrete gentil sobre o prazo.',
  ),
  (
    tag: 'Dia a dia',
    front: 'It\'s up to you, I\'m fine with either option.',
    back: 'Você decide, qualquer opção está boa para mim.',
  ),
  (
    tag: 'Reunião',
    front: 'We\'re running out of time, so let\'s wrap up.',
    back: 'Estamos ficando sem tempo, então vamos encerrar.',
  ),
  (
    tag: 'Trabalho',
    front: 'I\'m blocked until the design is approved.',
    back: 'Estou bloqueado até o design ser aprovado.',
  ),
  (
    tag: 'Tech',
    front: 'The API returns a 500 error when the payload is empty.',
    back: 'A API retorna erro 500 quando o payload está vazio.',
  ),
  (
    tag: 'Dia a dia',
    front: 'I\'ve been meaning to ask you something.',
    back: 'Eu estava querendo te perguntar uma coisa.',
  ),
  (
    tag: 'Reunião',
    front: 'Who\'s going to take the action items?',
    back: 'Quem vai ficar com os itens de ação?',
  ),
  (
    tag: 'Trabalho',
    front: 'Could you give me a heads-up before you deploy?',
    back: 'Você poderia me avisar antes de fazer o deploy?',
  ),
  (
    tag: 'Tech',
    front: 'It works on my machine, but not in CI.',
    back: 'Funciona na minha máquina, mas não no CI.',
  ),
  (
    tag: 'Dia a dia',
    front: 'That makes sense, I hadn\'t thought of it that way.',
    back: 'Faz sentido, eu não tinha pensado por esse lado.',
  ),
  (
    tag: 'Reunião',
    front: 'I\'ll send out the notes after the call.',
    back: 'Vou enviar as anotações depois da chamada.',
  ),
  (
    tag: 'Trabalho',
    front: 'I took the liberty of fixing a few typos.',
    back: 'Tomei a liberdade de corrigir alguns erros de digitação.',
  ),
  (
    tag: 'Tech',
    front: 'Let\'s keep the change small and easy to review.',
    back: 'Vamos manter a mudança pequena e fácil de revisar.',
  ),
  (
    tag: 'Reunião',
    front: 'That\'s a fair point, but I see it differently.',
    back: 'É um bom argumento, mas eu vejo de outra forma.',
  ),
  (
    tag: 'Trabalho',
    front: 'It slipped my mind, I\'ll do it right now.',
    back: 'Escapou da minha cabeça, vou fazer agora mesmo.',
  ),
  (
    tag: 'Tech',
    front: 'I can\'t reproduce the bug, do you have the steps?',
    back: 'Não consigo reproduzir o bug, você tem os passos?',
  ),
  (
    tag: 'Tech',
    front: 'We need to handle the case where the user is offline.',
    back: 'Precisamos tratar o caso em que o usuário está offline.',
  ),
  (
    tag: 'Tech',
    front: 'This query is slow because it scans the whole table.',
    back: 'Essa consulta está lenta porque varre a tabela inteira.',
  ),
];
