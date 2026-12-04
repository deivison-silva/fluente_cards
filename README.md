# Fluent Cards

[![CI](https://github.com/deivison-silva/fluente_cards/actions/workflows/ci.yml/badge.svg)](https://github.com/deivison-silva/fluente_cards/actions/workflows/ci.yml)

Aplicativo Flutter **offline-first** de **revisão espaçada** para brasileiros que trabalham com TI e travam ao falar inglês: na daily, no code review, em reuniões e em entrevistas. O app já vem com 80 frases desse dia a dia, e você cria as suas falando em português, com tradução no próprio celular. Cada frase vem com a pronúncia (IPA, leitura aproximada e fala rápida), e a revisão pode ser por leitura, de ouvido, por ditado ou dizendo a frase em inglês (modo Fala).

Tudo roda no aparelho: não há conta, servidor nem custo por uso. Por baixo, o app usa arquitetura `feature-first`, `Cubit` (`flutter_bloc`), SQLite com **Drift**, o algoritmo SM-2 em Dart puro e cerca de 350 testes automatizados rodando no CI.

## Telas

| Início | Revisão (verso, com pronúncia) | Biblioteca |
| :---: | :---: | :---: |
| ![Tela Início](docs/screenshots/01-home.png) | ![Verso do card com IPA, leitura aproximada e tradução](docs/screenshots/02-review.png) | ![Tela Biblioteca](docs/screenshots/03-library.png) |

| Modo Escuta | Modo Ditado | Novo card |
| :---: | :---: | :---: |
| ![Card com o texto escondido e botões para ouvir de novo ou devagar](docs/screenshots/04-listening.png) | ![Resultado do ditado palavra por palavra](docs/screenshots/05-dictation.png) | ![Frase traduzida do português, com pronúncia e fala rápida](docs/screenshots/06-new-card.png) |

## Funcionalidades

**Primeiro uso**
- **Tutorial de 5 telas** na primeira abertura: para quem o app serve (e para quem não serve), como criar cards, a pronúncia com um exemplo que dá para ouvir, a revisão e a rotina, com atalho para ligar os lembretes. Pode ser revisto em Perfil › Sobre.
- **Deck inicial de 80 frases de TI** com tradução, liberadas aos poucos e começando pela daily (5 por dia, ou mais quando faltam cards para completar a meta): daily, code review, entrevista, reunião, tech, trabalho, e-mail e dia a dia.

**Criar e editar cards**
- **Ditado em português:** você fala ou digita a frase e o app traduz para o inglês **no próprio celular** (Google ML Kit, offline depois de um download único de ~60 MB). O inglês é traduzido de volta para o português, para você conferir se o sentido bateu.
- **Português informal entendido:** "tô", "pra" e "cê" são normalizados antes de traduzir.
- **Memória de correções:** quando você corrige uma tradução, o app guarda a sua versão e a usa nas próximas vezes. As correções podem ser vistas, editadas e apagadas no Perfil.
- **Avisos de gramática:** a tradução de volta só confere o sentido. Por isso o editor aponta, enquanto você digita, três deslizes comuns de quem parte do português: pergunta indireta com a ordem invertida (*tell me where **is the station***), sujeito omitido (*Is raining*) e idade com *have* (*I have 30 years*).
- **Edição assistida:** ao editar um card, o painel do português vem preenchido com o verso, para ajustar e traduzir de novo, com "Voltar ao original".

**Pronúncia** (no verso do card e ao vivo no editor)
- **IPA** do inglês americano, no estilo dos dicionários para estudantes, com vogais longas marcadas (ʃiːp × ʃɪp).
- **Leitura aproximada para brasileiros,** com a sílaba forte em maiúsculas: *tired* → `TÁI-ârd`.
- **Na fala rápida:** reduções do dia a dia (*want to* → **wanna**, *could you* → **couldja**) e o "t" americano entre vogais, que soa como o "r" de "caro" (*water* → **WÓ-râr**, *not at all* → **ná-râ-ról**).
- **Formas fracas no meio da frase:** *going to* → /tə/, e *the* vira /ði/ antes de vogal.
- Uma legenda (botão "?") explica cada símbolo.

**Revisão**
- **SM-2** com passos de aprendizagem no mesmo dia (10 min → 1 h → 1 dia).
- **Meta diária** que limita a fila do dia; ao cumpri-la, há uma "rodada extra" opcional.
- **Quatro modos:**
  - **Leitura:** a frase aparece no card.
  - **Escuta:** a frase toca com o texto escondido.
  - **Ditado:** você escreve o que ouviu e o app confere palavra por palavra (acertou, quase, errou ou faltou). O que soa igual conta igual: maiúsculas, pontuação, apóstrofos ("Im", "its"), contrações ("I'm" = "I am") e números ("2" = "two") não são erros.
  - **Fala:** o card mostra o português e você diz (ou digita) em inglês. A resposta é conferida pelo som, como no ditado, e depois a frase certa toca. É o treino de produzir a frase, não só de reconhecê-la.
- **Voz em inglês** do próprio aparelho, com três velocidades (Devagar, Calma, Natural) e um botão "ouvir devagar" em todo card. Se o celular não tem voz em inglês, o app explica como instalar.
- **Desfazer avaliação,** sequência de dias, combos, mensagens de incentivo e confete ao concluir.

**Lembretes e dados**
- **Lembretes locais** que respeitam a meta diária, com horário de silêncio e sem push.
- **Backup automático diário** numa pasta que você escolhe, guardando os últimos 7 dias. Os arquivos ficam no aparelho mesmo se o app for desinstalado. Depois da primeira revisão, a Início pede para ligá-lo (e "Agora não" adia por uma semana).
- **"Enviar uma cópia"** para o Drive ou o e-mail, e **restaurar** a partir de um arquivo ou colando o JSON.

## Arquitetura

```mermaid
flowchart LR
  Shell["AppShell (NavigationBar)"] --> HomeUI["HomePage"]
  Shell --> ReviewUI["ReviewPage (Leitura / Escuta / Ditado / Fala)"]
  Shell --> LibraryUI["CardsLibraryPage / CardEditorPage"]
  HomeUI --> HomeCubit["HomeCubit"]
  ReviewUI --> ReviewCubit["ReviewCubit"]
  LibraryUI --> LibraryCubit["CardsLibraryCubit"]
  ReviewCubit --> Scheduler["SpacedRepetitionScheduler (SM-2, Dart puro)"]
  HomeCubit --> Repo["FlashcardRepository"]
  ReviewCubit --> Repo
  LibraryCubit --> Repo
  Repo --> Drift["DriftFlashcardRepository (SQLite)"]
  Repo -.-> InMem["InMemoryFlashcardRepository (testes)"]
  LibraryUI --> Assist["PhraseAssistant"]
  Assist --> Translator["MlKitPhraseTranslator (on-device)"]
  Assist --> Memory["DriftPhraseMemory (correções)"]
  ReviewUI --> Pron["PronunciationService (CMUdict)"]
  LibraryUI --> Pron
  ReviewUI --> Speaker["CardSpeaker (TTS)"]
  Backup["AutoBackupCubit"] --> Storage["AndroidBackupStorage (SAF)"]
```

Cada recurso fica em `lib/features/<recurso>/{domain,data,presentation}`. Integrações com a plataforma (voz, tradução, arquivos) ficam atrás de interfaces, e os testes usam versões falsas delas.

## Decisões técnicas & trade-offs

**Base**
- **`feature-first` pragmático:** `domain`, `data` e `presentation` separados, sem camadas de *use case* onde uma interface de repositório e uma função pura de domínio já bastam.
- **Drift (SQLite) em *isolate* separado** (`NativeDatabase.createInBackground`), hoje em `schemaVersion: 4`, com migrações `onUpgrade` (histórico de revisões, marcação do deck inicial e correções de tradução). `InMemoryFlashcardRepository` mantém os testes rápidos e determinísticos.
- **`Cubit` + `sealed class`:** estados explícitos (`ReviewLoading`, `ReviewInProgress`, `ReviewEmpty`, `ReviewCompleted`, `ReviewFailure`) com `switch` exaustivo na UI.
- **SM-2 com relógio injetável:** testes determinísticos. Um teste com relógio que avança de verdade protege a volta do card à fila da sessão.

**Identidade visual**
- **Ícone:** um balão de fala na frente de um card coral, juntando conversa e flashcard. Os SVGs ficam em `tool/brand/`, e `python3 tool/brand/render_icons.py` gera os mipmaps (adaptativo, monocromático e legado) e o ícone da loja.
- **Cores:** o verde-azulado (#0F766E) é a marca. O coral marca só energia: sequência, meta diária e confete. Na avaliação, Errei é vermelho, Bom verde-azulado e Fácil azul, para não confundir na pressa. Palavra certa no ditado e no Fala continua verde.
- **Fonte:** Plus Jakarta Sans (licença OFL) embutida, só nos títulos e na frase do card; o resto usa a fonte do sistema. A licença aparece em Perfil → Sobre → Licenças.

**Tradução**
- **ML Kit on-device em vez de uma API na nuvem:** é grátis, funciona offline e não tem custo por usuário. O preço é a qualidade, mais fraca em expressões. Por isso existem o português traduzido de volta e a memória de correções, que tem prioridade sobre a máquina.
- **Regra do R8 para o ML Kit** (`android/app/proguard-rules.pro`): no release, o R8 removia os construtores que o ML Kit chama por reflexão, e a tradução falhava com `MissingPluginException`. No debug, tudo funcionava.

**Pronúncia**
- **CMU Pronouncing Dictionary** (licença BSD, ~126 mil palavras) embutido como asset gzip de ~870 KB, gerado por `tool/build_pronunciation_asset.py`. Ele é lido em um *isolate* ao abrir o app, para não travar a interface. A licença aparece em Perfil → Sobre → Licenças.
- **Conversão própria de ARPAbet** para IPA e para a leitura em português, com divisão silábica por *maximal onset*.
- **Fala rápida conservadora:** "going to" só vira "gonna" antes de um verbo ("going to the store" não vira), uma pausa desfaz a redução e há no máximo 5 dicas por frase. A linha principal do IPA continua igual à do dicionário.

**Revisão**
- **Ditado que corrige a escuta, não a ortografia:** os dois lados são normalizados pelo som. O apóstrofo cai, as formas longas se juntam na contração ("I am" = "I'm" = "Im", "going to" = "gonna") e números viram palavras, então "its" e "it's" contam igual. O alinhamento palavra a palavra usa distância de edição com custos graduados, para que um erro de digitação ("trough") seja "quase" e não erro. O corretor do teclado fica desligado no campo, para não "corrigir" inglês para português.
- **Botões de voz acima do texto:** o alto-falante e o "ouvir devagar" ficam lado a lado na borda de cima do card, que reserva esse espaço, para nunca cobrirem frases longas.
- **Animações para celular fraco:** a referência é um Galaxy A12. O giro do card só anima uma matriz entre duas faces prontas. O confete tem camada própria (`RepaintBoundary`), redesenha sem reconstruir widgets e começa depois da entrada da tela. Tudo respeita a opção do sistema de reduzir animações.

**Backup**
- **Pasta escolhida pelo usuário (Storage Access Framework)** em vez da API do Google Drive. Não precisa de permissão de armazenamento, de login nem de projeto no Google Cloud, e os arquivos sobrevivem à desinstalação. Para proteger contra a perda do aparelho, há o "Enviar uma cópia" (via `FileProvider`).
- **Formato v3** (cards, histórico de revisões e correções de tradução). A importação é atômica e não duplica revisões; os formatos v1 e v2 continuam aceitos.

**Outros**
- **Textos com tom leve** centralizados em `lib/app/copy/fun_copy.dart`.
- **A meta puxa frases novas:** quando os cards vencidos não completam a meta, a fila adianta as próximas frases do deck que nunca foram revisadas (pelo histórico, já que um card que lapsou também volta a zero repetições). As revisões vêm primeiro, e a rodada extra só usa cards vencidos, para o deck não ser atropelado.
- **Lembretes:** uma única notificação local, com alarme inexato e reagendada ao reiniciar o celular. O texto respeita a meta: depois de cumpri-la, nada mais é anunciado no dia.

## Histórico de versões

- **V1 (4 semanas):** arquitetura base, SM-2, `ReviewCubit`, Drift, biblioteca com busca, tags e CRUD, tela Início, identidade visual (Deep Teal e modo escuro) e CI.
- **V1.1:** desfazer avaliação, histórico de revisões (`schemaVersion: 2`), sequência de dias e backup em JSON.
- **V1.2:** deck inicial semeado uma vez só (`schemaVersion: 3`), backup v2 com histórico, ícone próprio e assinatura de release via `key.properties`.
- **1.3.0:** Perfil (nome, meta, tema e cor), lembretes locais com horário de silêncio, giro 3D do card, deck inicial maior liberado em 10 cards por dia e o tom divertido.
- **1.4.0 / 1.4.1:** a meta diária passou a limitar a fila do dia, cards lidos em voz alta, ajuda para instalar uma voz em inglês e lembretes que respeitam a meta.
- **1.5.0:** cards criados por ditado em português com tradução offline e memória de correções (`schemaVersion: 4`), pronúncia em IPA e leitura aproximada, confete fluido em celulares fracos.
- **1.6.0:** backup automático diário (7 dias), "Enviar uma cópia" e restauração por arquivo, modo escuta, velocidade da voz e o botão "ouvir devagar".
- **1.7.0:** modos de revisão (Leitura, Escuta e Ditado), com o ditado conferido palavra por palavra, e a seção "Na fala rápida" na pronúncia.
- **1.7.1:** o ditado aceita o que soa igual ("Im", "its", "dont"), e os botões de voz deixaram de cobrir frases longas. Capturas de tela atualizadas.
- **1.8.0:** foco em quem trabalha com TI (deck inicial com 80 frases, de daily a entrevista), tutorial de primeiro uso, modo Fala (português → inglês falado), edição assistida pelo painel do português, avisos de gramática no editor, pedido de backup na Início, política de privacidade, identidade visual nova (ícone, fonte própria, coral de energia e card de revisão em pilha), card de revisão que mostra quando há mais texto para rolar e ritmo inicial mais leve: meta de 10 cards, com frases novas do deck entrando só para completar a meta, sem acumular revisões.

**Próximos passos (publicação na Play Store, adiada por enquanto):**
- relatório de erros;
- tela "Sobre" com contato e política de privacidade;
- backup nativo do Android para a conta Google;
- formulário de segurança dos dados (o reconhecimento de fala e o ML Kit podem falar com servidores do Google);
- teste fechado com 12 testadores por 14 dias.

## Como rodar

```bash
flutter pub get
dart run build_runner build
flutter run
```

## Qualidade, testes e CI

O CI (`.github/workflows/ci.yml`) roda a geração de código, a verificação de formatação, a análise estática, os testes e o build do APK de release. São **372 testes**, cobrindo:
- **Domínio:** SM-2, fila diária, sequência, lembretes, comparação do ditado, conversão ARPAbet → IPA e leitura, fala rápida, português informal e avisos de gramática (sem nenhum falso alarme no deck inicial).
- **Dados:** `DeckJsonCodec`, repositórios em memória e Drift, memória de correções, o dicionário de pronúncia embutido e o backup automático (rotação de 7 dias, falhas e perda de acesso à pasta).
- **Telas:** tutorial, Início (com o pedido de backup), revisão (voz, modos Escuta, Ditado e Fala), biblioteca, editor com tradução e edição assistida, Perfil, pronúncia e confete.

As capturas são do emulador (320×640), com a barra de status padronizada.

```bash
dart run build_runner build
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --release
```

> O APK gerado pelo CI é assinado com uma chave debug temporária, então serve só para validar o build. **Não o instale no seu celular**: ele não atualiza o app instalado com a sua chave de release.

Mudanças só em documentação podem ir com `[skip ci]` na mensagem do commit.

## Instalar no Android (uso pessoal)

Os dados (cards, agendamento, histórico e correções) existem **só no aparelho**. Instalar sempre com a mesma chave é o que permite atualizar sem desinstalar, porque desinstalar apaga o banco.

1. **Chave de release (uma vez):** gere o keystore **fora do projeto**. O comando é interativo e pede as senhas.
   ```bash
   mkdir -p ~/keys
   keytool -genkeypair -v -keystore ~/keys/fluent_cards-release.jks \
     -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 \
     -alias fluent_cards
   cp android/key.properties.example android/key.properties
   ```
   - Preencha o `android/key.properties`, que é ignorado pelo git. Em PKCS12, a senha do store e a da chave são a mesma.
   - **Guarde o `.jks` e a senha** num gerenciador de senhas ou na nuvem. Sem eles, nenhum build futuro instala por cima do app.
   - Sem o `key.properties`, o build release local **para logo no início**, com uma mensagem explicando o que fazer. Só o CI, que define `CI=true`, assina com a chave debug.
2. **Build:** confira o ABI do aparelho com `adb shell getprop ro.product.cpu.abi` (quase sempre `arm64-v8a`) e gere o APK.
   ```bash
   flutter build apk --release --target-platform android-arm64
   ```
   - O APK sai com ~39 MB. Boa parte disso é a biblioteca de tradução do ML Kit (~16 MB por arquitetura).
   - O `build.gradle.kts` deixa de fora as bibliotecas nativas das outras arquiteturas, porque o `--target-platform` sozinho só filtra as do Flutter.
   - Evite `--split-per-abi`: ele soma 2000 ao `versionCode`, e um APK universal depois seria recusado como versão mais antiga.
3. **Instalar ou atualizar:** use `adb install -r build/app/outputs/flutter-apk/app-release.apk` (o `-r` preserva os dados), ou abra o APK no próprio celular e toque em "Atualizar".
4. **Backup:** ligue em Perfil → Dados → **Backup automático** e escolha uma pasta (por exemplo, Documentos/FluentCards).
   - **Antes de trocar de aparelho,** use **"Enviar uma cópia"** para o Drive ou o e-mail.
   - **Para restaurar,** use Perfil → Dados → **Restaurar backup** → "Escolher arquivo".

## Documentação

O guia passo a passo em [`docs/`](docs/README.md) documenta a construção da **Semana 1** e é mantido como registro histórico. O estado atual do projeto é o descrito neste README.
