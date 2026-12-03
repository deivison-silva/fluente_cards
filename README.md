# Fluent Cards

[![CI](https://github.com/deivison-silva/fluente_cards/actions/workflows/ci.yml/badge.svg)](https://github.com/deivison-silva/fluente_cards/actions/workflows/ci.yml)

Aplicativo Flutter offline-first focado em **revisão espaçada (Spaced Repetition)** para prática diária de frases e expressões em inglês — construído com arquitetura `feature-first`, `Cubit` (`flutter_bloc`), persistência local em **SQLite com Drift**, algoritmo SM-2 em Dart puro e testes automatizados rodando em CI.

## Telas

| Início | Revisar | Biblioteca |
| :---: | :---: | :---: |
| ![Tela Início](docs/screenshots/01-home.png) | ![Tela Revisar](docs/screenshots/02-review.png) | ![Tela Biblioteca](docs/screenshots/03-library.png) |

## Arquitetura

```mermaid
flowchart LR
  Shell["AppShell (NavigationBar)"] --> HomeUI["HomePage"]
  Shell --> ReviewUI["ReviewPage"]
  Shell --> LibraryUI["CardsLibraryPage / CardEditorPage"]
  HomeUI --> HomeCubit["HomeCubit (flutter_bloc)"]
  ReviewUI --> ReviewCubit["ReviewCubit (flutter_bloc)"]
  LibraryUI --> LibraryCubit["CardsLibraryCubit (flutter_bloc)"]
  ReviewCubit --> Scheduler["SpacedRepetitionScheduler (Pure Dart SM-2)"]
  HomeCubit --> RepoInterface["FlashcardRepository (Interface)"]
  ReviewCubit --> RepoInterface
  LibraryCubit --> RepoInterface
  RepoInterface --> Drift["DriftFlashcardRepository (SQLite - Produção)"]
  RepoInterface -.-> InMem["InMemoryFlashcardRepository (Testes)"]
```

## Decisões Técnicas & Trade-offs

- **Arquitetura `feature-first` pragmática:** separação clara entre `domain`, `data` e `presentation` sem camadas de *use case* redundantes onde uma interface de repositório + função pura de domínio já resolvem com alta testabilidade.
- **Persistência local com Drift (SQLite):** `DriftFlashcardRepository` persiste cards e histórico de agendamento no diretório de documentos do dispositivo usando `NativeDatabase.createInBackground` (em *isolate* separado) com seed automático do deck inicial apenas no primeiro uso (`seedStarterDeckOnce`, marcado na tabela `AppMeta`). `InMemoryFlashcardRepository` continua disponível para testes rápidos e determinísticos.
- **Gerenciamento de estado com `Cubit` + `sealed class` (Dart 3):** estados explícitos (`ReviewLoading`, `ReviewInProgress`, `ReviewEmpty`, `ReviewCompleted`, `ReviewFailure`) com `switch` exaustivo na UI — eliminando estados impossíveis e `setState` espalhado.
- **Algoritmo SM-2 em Dart puro com relógio injetável:** `SpacedRepetitionScheduler` suporta passos intradia de aprendizagem (`10 min` → `1 h` → `1 dia`) para cards novos e para cards que voltam a errar depois de um lapso, e recebe `clock` por injeção, mantendo os testes unitários determinísticos. Um teste com relógio que avança (como o `DateTime.now()` real) protege a decisão de recolocar o card na fila da sessão.
- **Tom divertido:** mensagens durante a sessão (combo de acertos, metade do caminho, incentivo após um erro), resumo ao concluir com confete, sequência e meta do dia, horário do próximo card na tela vazia e notificações com textos variados. Todos os textos ficam em `lib/app/copy/fun_copy.dart`.
- **Perfil e configurações:** ícone no topo do Início. Nome e avatar, meta diária (progresso no Início), tema claro/escuro/sistema e cor de destaque, lembretes e backup. Tudo fica no aparelho (`shared_preferences`).
- **Lembretes locais:** uma única notificação agendada para o próximo card pendente ("assim que houver") ou um aviso diário em horário fixo, com horário de silêncio. Sem servidor nem push; usa alarme inexato e é reagendada ao reiniciar o celular. Se os avisos atrasarem, libere o app da otimização de bateria (atalho no Perfil).
- **Backup offline com histórico:** Exportar copia um JSON compacto (formato v2) com os cards e o histórico de revisões, então a sequência de dias sobrevive à restauração. Importar é atômico e não duplica revisões ao reimportar o mesmo backup; arquivos v1 continuam aceitos.
- **Fora da V1 de propósito:** sem login/backend e sem áudio/TTS para manter o app 100% offline-first, rápido e com escopo controlado.

## Roadmap (4 Semanas)

- [x] **Semana 1:** Arquitetura base, algoritmo SM-2 em Dart puro, `ReviewCubit`, UI de revisão, testes unitários/widget e CI no GitHub Actions.
- [x] **Semana 2:** Persistência local real com **Drift (SQLite)**, testes contra SQLite em memória, `NavigationBar` e tela de biblioteca com busca, filtro por tag e CRUD de cards.
- [x] **Semana 3:** Tela Home (resumo diário, pendentes por tag, contagem em dia e atalhos rápidos) + testes unitários e de widget.
- [x] **Semana 4:** Prints reais no README, revisão final de lint/metadados, identidade visual própria (Deep Teal + Dark Mode), preview de intervalos e validação do APK release para a V1.
- [x] **V1.1:** Desfazer avaliação (`Undo`) na revisão, histórico de revisões (`ReviewLogs` no Drift `schemaVersion: 2` com migração `onUpgrade`), streak diário e revisados hoje na Home, e backup offline do deck (Exportar/Importar JSON).
- [x] **V1.2:**
  - Deck inicial semeado só uma vez (`AppMeta`, `schemaVersion: 3`).
  - "Errei" volta a encerrar a sessão no relógio real, e o reaprendizado após um lapso ficou consistente.
  - O card de revisão rola com frases longas ou fonte grande.
  - Atualização ao voltar do segundo plano, e o botão Voltar leva à Início.
  - Backup v2 com histórico e o botão "Colar e importar".
  - Validação clara na importação.
  - Ícone próprio (adaptativo e monocromático).
  - Assinatura de release via `key.properties`.

## Como rodar

```bash
flutter pub get
dart run build_runner build
flutter run
```

## Qualidade, Testes e CI

O workflow de CI (`.github/workflows/ci.yml`) executa geração de código, verificação de formatação, análise estática, testes automatizados e build de APK release. Os testes são, atualmente, 74 e cobrem:
- SM-2, `DeckJsonCodec`, `InMemoryFlashcardRepository` e `DriftFlashcardRepository`;
- `HomeCubit`, `ReviewCubit` e `CardsLibraryCubit`;
- `AppShell`, `HomePage`, `ReviewPage` e `CardsLibraryPage`.

Os comandos são:

```bash
dart run build_runner build
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --release
```

> O APK gerado pelo CI é assinado com uma chave debug temporária do runner, então serve só para validar o build. **Não o instale no seu celular**: ele não atualiza o app instalado com a sua chave de release.

## Instalar no Android (uso pessoal)

Os dados (cards, agendamento e histórico) existem **só no aparelho**. Instalar sempre com a mesma chave é o que permite atualizar sem desinstalar, porque desinstalar apaga o banco.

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
   - Sem o `key.properties`, o build release local **para logo no início**, com uma mensagem explicando o que fazer. Isso evita instalar no celular um APK assinado com a chave debug. Só o CI, que define `CI=true`, assina com a chave debug.
2. **Build:** confira o ABI do aparelho com `adb shell getprop ro.product.cpu.abi` (quase sempre `arm64-v8a`) e gere o APK.
   ```bash
   flutter build apk --release --target-platform android-arm64
   ```
   - O APK sai com ~20 MB, contra ~57 MB do universal.
   - Evite `--split-per-abi`: ele soma 2000 ao `versionCode`, e um APK universal depois seria recusado como versão mais antiga.
3. **Instalar ou atualizar:** use `adb install -r build/app/outputs/flutter-apk/app-release.apk`. O `-r` preserva os dados.
4. **Antes de desinstalar ou trocar de aparelho:** Início → ícone de perfil → Dados → **Exportar backup (JSON)**, e guarde o texto copiado (nota, e-mail para você). Para restaurar, use Perfil → Dados → Importar backup (JSON) → **Colar e importar**.

## Documentação

O guia passo a passo em [`docs/`](docs/README.md) documenta a construção da **Semana 1** e é mantido como registro histórico. O estado atual do projeto é o descrito neste README.
