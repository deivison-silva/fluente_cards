import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

/// How many starter cards become due per day, so a fresh install does not
/// start with one huge session. Five new cards plus the reviews they bring
/// back fill about the default daily goal of 10, so nothing piles up.
const int starterCardsPerDay = 5;

/// Starter deck seeded on first launch (in-memory repo and SQLite).
/// Phrases a Brazilian in tech says at work (the daily, code review,
/// meetings, interviews), with Brazilian Portuguese translations, released
/// in batches of [starterCardsPerDay] (the first batch is due now) in list
/// order: the daily comes first.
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

/// How many phrases the starter deck has.
int get starterDeckSize => _starterPhrases.length;

typedef _Phrase = ({String tag, String front, String back});

const List<_Phrase> _starterPhrases = [
  (
    tag: 'Daily',
    front: 'Yesterday I worked on the login bug, and today I\'m picking up the payment flow.',
    back: 'Ontem trabalhei no bug do login e hoje vou pegar o fluxo de pagamento.',
  ),
  (
    tag: 'Reunião',
    front: 'Could you walk me through how this endpoint works?',
    back: 'Você poderia me explicar passo a passo como esse endpoint funciona?',
  ),
  (
    tag: 'Daily',
    front: 'I don\'t have any blockers right now.',
    back: 'Não tenho nenhum impedimento no momento.',
  ),
  (
    tag: 'Tech',
    front: 'Can you take a look at my pull request?',
    back: 'Você pode dar uma olhada no meu pull request?',
  ),
  (
    tag: 'Daily',
    front:
        'I\'m still working on the migration. It should be done by tomorrow.',
    back: 'Ainda estou trabalhando na migração. Deve ficar pronta até amanhã.',
  ),
  (
    tag: 'Reunião',
    front: 'Sorry, could you repeat that? The connection dropped.',
    back: 'Desculpe, pode repetir? A conexão caiu.',
  ),
  (
    tag: 'Daily',
    front: 'Quick update: the fix is already in review.',
    back: 'Atualização rápida: a correção já está em revisão.',
  ),
  (
    tag: 'Trabalho',
    front: 'I\'m swamped this week, can we push it to Monday?',
    back: 'Estou atolado esta semana, podemos empurrar para segunda?',
  ),
  (
    tag: 'Daily',
    front: 'I\'m waiting on the backend team to update the API.',
    back: 'Estou esperando o time de backend atualizar a API.',
  ),
  (
    tag: 'Daily',
    front: 'Nothing new from my side.',
    back: 'Nada de novo da minha parte.',
  ),
  (
    tag: 'Trabalho',
    front: 'I need to follow through on this task before Friday.',
    back: 'Preciso levar essa tarefa até o fim antes de sexta-feira.',
  ),
  (
    tag: 'Daily',
    front: 'Can we sync after the daily to talk about this?',
    back: 'Podemos alinhar isso depois da daily?',
  ),
  (
    tag: 'Tech',
    front: 'We ran into a crash in production right after the release.',
    back: 'Encontramos um crash em produção logo após o lançamento.',
  ),
  (
    tag: 'Code review',
    front: 'Nice catch! I\'ll fix it.',
    back: 'Bem observado! Vou corrigir.',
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
    tag: 'Entrevista',
    front: 'Let me tell you a bit about my background.',
    back: 'Deixa eu contar um pouco sobre a minha trajetória.',
  ),
  (
    tag: 'Reunião',
    front: 'Let\'s circle back to this after the demo.',
    back: 'Vamos retomar esse assunto depois da demo.',
  ),
  (
    tag: 'Daily',
    front: 'I\'ll pair with Lucas on this today.',
    back: 'Vou parear com o Lucas nisso hoje.',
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
    tag: 'Code review',
    front: 'Could you split this pull request into smaller ones?',
    back: 'Você poderia dividir esse pull request em outros menores?',
  ),
  (
    tag: 'Dia a dia',
    front: 'Do you mind if I open the window?',
    back: 'Você se importa se eu abrir a janela?',
  ),
  (
    tag: 'Entrevista',
    front: 'I\'ve been working as a backend developer for five years.',
    back: 'Trabalho como desenvolvedor backend há cinco anos.',
  ),
  (
    tag: 'Trabalho',
    front: 'Let me know if you need a hand with that.',
    back: 'Me avise se precisar de uma ajuda com isso.',
  ),
  (
    tag: 'E-mail',
    front: 'Thanks in advance for your help.',
    back: 'Agradeço desde já pela ajuda.',
  ),
  (
    tag: 'Daily',
    front: 'I underestimated this task. I need one more day.',
    back: 'Subestimei essa tarefa. Preciso de mais um dia.',
  ),
  (
    tag: 'Dia a dia',
    front: 'I couldn\'t make it because I got stuck in traffic.',
    back: 'Não consegui chegar porque fiquei preso no trânsito.',
  ),
  (
    tag: 'Code review',
    front: 'Why did you choose this approach over a simple loop?',
    back: 'Por que você escolheu essa abordagem em vez de um loop simples?',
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
    tag: 'Entrevista',
    front: 'In my last project, I led the migration to microservices.',
    back: 'No meu último projeto, liderei a migração para microsserviços.',
  ),
  (
    tag: 'Tech',
    front: 'I\'ll roll back the change until we find the root cause.',
    back: 'Vou reverter a mudança até encontrarmos a causa raiz.',
  ),
  (
    tag: 'Daily',
    front: 'I\'ll be out tomorrow afternoon.',
    back: 'Vou estar fora amanhã à tarde.',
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
    tag: 'Code review',
    front: 'This is just a nitpick, feel free to ignore it.',
    back: 'É só um detalhe, pode ignorar se quiser.',
  ),
  (
    tag: 'Reunião',
    front: 'Can everyone see my screen?',
    back: 'Todos conseguem ver minha tela?',
  ),
  (
    tag: 'Entrevista',
    front: 'That\'s a great question. Let me think for a second.',
    back: 'Ótima pergunta. Deixa eu pensar um pouco.',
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
    tag: 'Daily',
    front: 'I\'m waiting for QA to test it.',
    back: 'Estou esperando o QA testar.',
  ),
  (
    tag: 'E-mail',
    front: 'Apologies for the delayed response.',
    back: 'Peço desculpas pela demora na resposta.',
  ),
  (
    tag: 'Code review',
    front: 'I left a few comments on your PR.',
    back: 'Deixei alguns comentários no seu PR.',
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
    tag: 'Entrevista',
    front: 'I\'d approach this problem by breaking it into smaller parts.',
    back: 'Eu abordaria esse problema dividindo-o em partes menores.',
  ),
  (
    tag: 'Trabalho',
    front: 'We\'re on track to deliver by the end of the month.',
    back: 'Estamos no caminho certo para entregar até o fim do mês.',
  ),
  (
    tag: 'Daily',
    front: 'Sorry I\'m late, I was in another meeting.',
    back: 'Desculpa o atraso, eu estava em outra reunião.',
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
    tag: 'Code review',
    front: 'Could you add a test for this edge case?',
    back: 'Você poderia adicionar um teste para esse caso de borda?',
  ),
  (
    tag: 'Dia a dia',
    front: 'It\'s up to you, I\'m fine with either option.',
    back: 'Você decide, qualquer opção está boa para mim.',
  ),
  (
    tag: 'Entrevista',
    front: 'One of my weaknesses is that I sometimes take on too much.',
    back: 'Um dos meus pontos fracos é que às vezes eu assumo coisas demais.',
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
    tag: 'Code review',
    front: 'I think this variable name could be clearer.',
    back: 'Acho que o nome dessa variável poderia ser mais claro.',
  ),
  (
    tag: 'Tech',
    front: 'The API returns a 500 error when the payload is empty.',
    back: 'A API retorna erro 500 quando o payload está vazio.',
  ),
  (
    tag: 'Entrevista',
    front: 'I\'m looking for a role where I can grow technically.',
    back: 'Estou procurando uma vaga onde eu possa crescer tecnicamente.',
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
    tag: 'Code review',
    front: 'I\'ve addressed your comments. Could you take another look?',
    back: 'Resolvi seus comentários. Você pode dar mais uma olhada?',
  ),
  (
    tag: 'Trabalho',
    front: 'Could you give me a heads-up before you deploy?',
    back: 'Você poderia me avisar antes de fazer o deploy?',
  ),
  (
    tag: 'Entrevista',
    front: 'Could you tell me more about the team I\'d be working with?',
    back: 'Você poderia me contar mais sobre o time com que eu trabalharia?',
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
    tag: 'Code review',
    front: 'Looks good to me. Approved!',
    back: 'Pra mim está ok. Aprovado!',
  ),
  (
    tag: 'Reunião',
    front: 'I\'ll send out the notes after the call.',
    back: 'Vou enviar as anotações depois da chamada.',
  ),
  (
    tag: 'Entrevista',
    front: 'What does a typical day look like in this role?',
    back: 'Como é um dia típico nessa função?',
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
    tag: 'Code review',
    front: 'We already have a helper that does this.',
    back: 'Já temos uma função auxiliar que faz isso.',
  ),
  (
    tag: 'Reunião',
    front: 'That\'s a fair point, but I see it differently.',
    back: 'É um bom argumento, mas eu vejo de outra forma.',
  ),
  (
    tag: 'Entrevista',
    front: 'I\'m not sure about the answer, but this is how I would find out.',
    back: 'Não tenho certeza da resposta, mas é assim que eu descobriria.',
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
    tag: 'Code review',
    front: 'Let\'s merge this after the release.',
    back: 'Vamos fazer o merge disso depois do release.',
  ),
  (
    tag: 'Tech',
    front: 'We need to handle the case where the user is offline.',
    back: 'Precisamos tratar o caso em que o usuário está offline.',
  ),
  (
    tag: 'Entrevista',
    front:
        'I\'m comfortable with English, but I may ask you to repeat something.',
    back: 'Me viro bem em inglês, mas talvez eu peça para você repetir algo.',
  ),
  (
    tag: 'Tech',
    front: 'This query is slow because it scans the whole table.',
    back: 'Essa consulta está lenta porque varre a tabela inteira.',
  ),
];
