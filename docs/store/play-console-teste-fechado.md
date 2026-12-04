# Play Console: do zero ao teste fechado

Roteiro para publicar o Fluent Cards 1.8.0 (versionCode 11) num **teste
fechado**. Os textos e as respostas estão em [listing.md](listing.md); as
imagens, nesta pasta. Os nomes dos menus podem variar um pouco no Console.

Arquivo para enviar: `build/app/outputs/bundle/release/app-release.aab`
(gere de novo com `flutter build appbundle --release` se tiver mudado algo).

## 0. Antes de abrir o Console

1. **Guarde uma cópia da chave de upload fora do computador** (o `.jks` e as
   senhas do `key.properties`). Por exemplo, num pendrive e num cofre de
   senhas. Sem ela você não consegue enviar atualizações.
   (Dá para pedir ao suporte uma chave nova, mas leva dias.)
2. Separe a lista de testadores: **e-mails de Conta Google** (Gmail ou
   Workspace). Mire em uns 20 para sobrarem 12 ativos.

## 1. Conta de desenvolvedor

1. **Descubra se a conta é anterior a 13/11/2023.** Em Painel ou em
   *Publicar app de produção*, contas novas mostram o requisito de "teste
   fechado com 12 testadores por 14 dias". Se esse aviso **não** aparecer, a
   conta é antiga: você pode ir direto para produção (passo 8) e o teste
   fechado fica opcional.
2. **Hoje:** em *Configurações › Detalhes do desenvolvedor*, confirme o
   **e-mail** e o **telefone** de contato (o Console manda códigos). Se
   pedir verificação de identidade, faça também: leva dias, e sem ela nada
   é publicado.
3. **Declaração de comerciante**: escolha **não sou comerciante** (o app é
   gratuito e não vende nada).
4. **Pergunte ao suporte sobre o prazo de inatividade** (*Ajuda › Fale
   conosco*). Sugestão de texto:
   > Minha conta aparece como inativa, com prazo até 14/01/2027. Publicar
   > um app num teste fechado (closed testing) conta como atividade, ou
   > preciso publicar em produção antes dessa data?

   Pela ajuda do Google, publicar no teste interno ou fechado parece
   contar, e é por isso que a AAB vai primeiro ao teste interno (passo 5).
   Mesmo assim, mantenha a pergunta e guarde a produção como plano
   reserva. Com a conta nova, ele seria: teste fechado aberto até ~10/12,
   14 dias até ~24/12, pedido de produção e revisão (até 7 dias, mais
   lenta no fim de ano).

## 2. Criar o app

*Todos os apps › Criar app*:

| Campo | Valor |
| --- | --- |
| Nome do app | Fluent Cards: inglês pra TI |
| Idioma padrão | Português (Brasil) – pt-BR |
| App ou jogo | App |
| Gratuito ou pago | **Gratuito** (não dá para mudar depois) |
| Declarações | marque as duas (políticas e leis de exportação dos EUA) |

## 3. Configurar o app (Painel › "Configure seu app")

Cada item abaixo é uma tarefa do Painel:

1. **Política de privacidade**:
   `https://deivison-silva.github.io/fluente_cards/privacidade.html`
2. **Acesso a apps**: *Todas as funcionalidades estão disponíveis sem
   restrições de acesso* (não há login).
3. **Anúncios**: *Não, meu app não contém anúncios*.
4. **Classificação de conteúdo**: informe seu e-mail e escolha a categoria
   *Referência, notícias ou educação*. Responda **não** a tudo (violência,
   sexo, linguagem, drogas, apostas, interação entre usuários, localização,
   compras digitais). Salve e envie.
5. **Público-alvo**: **18 anos ou mais**. Não marque faixas abaixo de 13:
   isso traz as regras do programa Famílias.
6. **Apps de notícias**: não. **Apps governamentais**: não. **Recursos
   financeiros**: o app não oferece nenhum. **Saúde**: não.
7. **ID de publicidade**: *Não* (o manifesto final não tem a permissão
   `AD_ID`; conferido no build 1.8.0).
8. **Segurança dos dados**: use a tabela da seção *Segurança dos dados* de [listing.md](listing.md).
   - Coleta ou compartilha dados? **Sim**.
   - Criptografados em trânsito? **Sim**.
   - Exclusão: *não oferece pedido de exclusão* (os dados ficam no celular).
     Se o formulário exigir um caminho, aponte para a política.
   - Tipos: *Diagnóstico*, *Dispositivo ou outros IDs* e *Gravações de voz
     ou som* (efêmero e opcional), cada um com as respostas da tabela.
   - Revise o resumo antes de enviar. Ele aparece na página da loja.
9. **Categoria e contatos** (*Presença na loja › Configurações da loja*):
   categoria **Educação**; e-mail `deivison.ds1999@gmail.com`; site e
   telefone podem ficar em branco.

## 4. Página principal da loja

*Presença na loja › Página principal da loja*:

- **Nome**, **descrição curta** e **descrição completa**: copie de
  [listing.md](listing.md).
- **Ícone**: `icon-512.png`.
- **Recurso gráfico** (imagem de destaque): `feature-graphic.png`.
- **Capturas de tela do telefone**, nesta ordem:
  `screenshot-01-para-quem.png`, `-02-criar`, `-03-fala`,
  `-04-correcao`, `-05-inicio`.
- Tablets: pode deixar sem. O app só não aparece em destaque para tablet.

## 5. Teste interno (primeiro envio)

A AAB vai primeiro ao teste interno: é o jeito mais rápido de ter uma
versão publicada na conta, e serve de ensaio antes do teste fechado.

*Testar e lançar › Teste › Teste interno*:

1. **Testadores**: crie uma lista só com o seu e-mail (até 100 pessoas).
2. **Criar nova versão**:
   - Aceite a **Assinatura de apps do Google Play** (recomendado). Sua
     chave vira a chave de upload.
   - Envie `app-release.aab`. O Console deve mostrar **11 (1.8.0)**.
   - Nome da versão `1.8.0` e as notas de *Notas da versão 1.8.0* em
     [listing.md](listing.md).
3. *Avançar › Salvar › Iniciar lançamento*. O teste interno costuma ficar
   disponível em minutos ou poucas horas.
4. Abra o link de participação e confira a página e a instalação. Cuidado
   com o A12: a Play assina o app com a chave do Google, então ela não
   instala por cima da cópia instalada por APK. Teste noutro aparelho ou
   noutra conta, ou só confira a página.

## 6. Teste fechado

*Testar e lançar › Teste › Teste fechado*:

1. Use a faixa padrão (*Closed testing – Alpha*) ou crie uma.
2. **Países/regiões**: Brasil (e outros, se tiver testadores fora).
3. **Testadores**: *Criar lista de e-mails*, por exemplo "Testadores TI".
   Cole os e-mails separados por vírgula. Em *Feedback*, coloque seu e-mail.
4. **Criar nova versão**: use *Promover versão* no teste interno, ou
   escolha a mesma AAB na *Biblioteca de app bundles*. Não precisa enviar
   o arquivo de novo.
5. *Avançar › Salvar › Enviar para revisão* (ou *Iniciar lançamento*). Se o
   Console listar avisos, leia: avisos não impedem o envio, erros sim.
6. A primeira revisão costuma levar de 1 a 7 dias. A versão só fica
   disponível depois dela.

## 7. Durante os 14 dias

1. Depois da aprovação, copie o **link de participação** da aba
   *Testadores* e mande para a lista. O testador precisa: (a) estar com o
   e-mail na lista, (b) abrir o link e tocar em *Torne-se um testador*,
   (c) instalar pela Play Store.
2. Conta só quem **aceitou o convite e continua inscrito**. Os 14 dias
   precisam ser **seguidos**, com pelo menos 12 testadores inscritos o tempo
   todo. Peça para ninguém sair do teste nem desinstalar até você avisar.
3. Peça uso de verdade. O Google pergunta sobre o engajamento ao liberar a
   produção. Sugestão de mensagem no dia 8:
   > Dá 2 minutos? (1) Qual frase você mais treinou? (2) O modo Fala
   > entendeu o que você disse? (3) Alguma coisa travou ou ficou confusa?
4. Se corrigir algo, suba uma versão nova no mesmo teste (versionCode 12,
   13…). Isso não zera a contagem.

## 8. Produção

- **Conta antiga** (sem o requisito do teste): *Testar e lançar ›
  Produção › Criar nova versão*. Envie o mesmo AAB (ou promova a versão do
  teste fechado), países Brasil, e envie para revisão.
- **Conta nova**: depois dos 14 dias, *Painel › Pedir acesso à produção*.
  Responda o questionário: como recrutou os testadores, o que eles
  testaram, o que mudou com o feedback e por que o app está pronto. Use as
  respostas do dia 8. A análise leva até 7 dias; aprovada, siga o caminho
  da conta antiga acima.
