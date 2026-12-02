# Etapa 7 — GitHub Actions CI, `README.md`, Validação e Publicação

Nesta etapa final configuramos a esteira de qualidade automática, escrevemos um `README.md` com cara de engenharia (diagrama + decisões técnicas + roadmap), validamos tudo localmente e publicamos o repositório no GitHub.

---

## 1. Workflow de CI no GitHub Actions

**Arquivo:** `.github/workflows/ci.yml`

Roda em `ubuntu-latest` (rápido e econômico) a cada `push` ou `pull_request` na branch `main`, verificando formatação, análise estática e testes.

```yaml
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Setup Flutter
        uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true

      - name: Install dependencies
        run: flutter pub get

      - name: Check formatting
        run: dart format --output=none --set-exit-if-changed .

      - name: Analyze code
        run: flutter analyze

      - name: Run tests
        run: flutter test
```

---

## 2. `README.md` Técnico na Raiz do Projeto

**Arquivo:** `README.md`

> Lembre-se de ajustar o usuário na URL do badge caso o seu usuário no GitHub seja diferente de `deivison-silva`.

````markdown
# Fluent Cards

[![CI](https://github.com/deivison-silva/fluent_cards/actions/workflows/ci.yml/badge.svg)](https://github.com/deivison-silva/fluent_cards/actions/workflows/ci.yml)

Aplicativo Flutter focado em **revisão espaçada (Spaced Repetition)** para prática diária de frases e expressões em inglês — construído com arquitetura `feature-first`, `Cubit` (`flutter_bloc`), algoritmo SM-2 em Dart puro e testes automatizados rodando em CI desde o primeiro commit.

## Arquitetura

```mermaid
flowchart LR
  UI["ReviewPage (Flutter UI)"] --> Cubit["ReviewCubit (flutter_bloc)"]
  Cubit --> Scheduler["SpacedRepetitionScheduler (Pure Dart SM-2)"]
  Cubit --> RepoInterface["FlashcardRepository (Interface)"]
  RepoInterface -.-> InMem["InMemoryFlashcardRepository (Semana 1)"]
  RepoInterface -.-> Drift["DriftFlashcardRepository / SQLite (Semana 2)"]
```

## Decisões Técnicas & Trade-offs

- **Arquitetura `feature-first` pragmática:** separação clara entre `domain`, `data` e `presentation` sem camadas de *use case* redundantes onde uma interface de repositório + função pura de domínio já resolvem com alta testabilidade.
- **Gerenciamento de estado com `Cubit` + `sealed class` (Dart 3):** estados explícitos (`ReviewLoading`, `ReviewInProgress`, `ReviewEmpty`, `ReviewCompleted`, `ReviewFailure`) com `switch` exaustivo na UI — eliminando estados impossíveis e `setState` espalhado.
- **Relógio injetável no algoritmo SM-2:** `SpacedRepetitionScheduler` recebe `clock` por injeção para manter todos os testes unitários 100% determinísticos, sem dependência de `DateTime.now()`.
- **Fora da V1 de propósito:** sem login/backend e sem áudio/TTS para manter o app 100% offline-first, rápido e com escopo controlado.

## Roadmap (4 Semanas)

- [x] **Semana 1:** Arquitetura base, algoritmo SM-2 em Dart puro, `ReviewCubit`, UI de revisão, testes unitários/widget e CI no GitHub Actions.
- [ ] **Semana 2:** Persistência local real com **Drift (SQLite)** + tela de biblioteca/cadastro de cards.
- [ ] **Semana 3:** Tela Home (resumo diário/contagem de pendentes) + ampliação dos testes (repositório Drift em memória + widget tests de erro/vazio).
- [ ] **Semana 4:** Prints/GIF no README, revisão final de lint e publicação da V1.

## Como rodar

```bash
flutter pub get
flutter run
```

## Qualidade e Testes

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```
````

---

## 3. Validação Local (mesmos checks do CI)

Execute os comandos abaixo na raiz do projeto. Primeiro formate automaticamente e depois rode a bateria completa:

```bash
dart format .
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

### Resultado esperado
- `dart format --output=none --set-exit-if-changed .` → **0 arquivos alterados** (exit code `0`)
- `flutter analyze` → **`No issues found!`**
- `flutter test` → **`All tests passed!` (11 testes passando)**

Execute também o app no emulador/dispositivo para ver o resultado visual:

```bash
flutter run
```

---

## 4. Inicializar o Git e Publicar no GitHub

1. Crie um repositório público vazio chamado **`fluent_cards`** na sua conta do GitHub (sem inicializar README nem `.gitignore` lá, pois eles já existem localmente).
2. No terminal, dentro de `fluent_cards/`:

```bash
git init -b main
git add .
git commit -m "feat: initial week 1 setup with SM-2 domain, ReviewCubit, tests and CI"
git remote add origin https://github.com/deivison-silva/fluent_cards.git
git push -u origin main
```

3. Abra a aba **Actions** no repositório do GitHub e aguarde o workflow **CI** concluir. Quando ficar verde, o badge no topo do `README.md` aparecerá automaticamente como **`passing`**.

---

## Checklist Final

- [ ] `.github/workflows/ci.yml` criado
- [ ] `README.md` atualizado
- [ ] `dart format --output=none --set-exit-if-changed .` passou
- [ ] `flutter analyze` com 0 issues
- [ ] `flutter test` com 11/11 testes passando
- [ ] Repositório publicado no GitHub com CI verde

---

## Conteúdos Complementares

- [GitHub Actions — Quickstart](https://docs.github.com/en/actions/get-started/quickstart) — fundamentos de workflows, jobs, triggers (`push`/`pull_request`) e runners.
- [Action `subosito/flutter-action`](https://github.com/subosito/flutter-action) — documentação oficial da action usada para instalar e fazer cache do Flutter no CI.
- [Dart Format — Referência Oficial](https://dart.dev/tools/dart-format) — uso das flags `--output=none --set-exit-if-changed` em pipelines de CI.
- [Dart Analyze — Análise Estática](https://dart.dev/tools/dart-analyze) — como customizar regras no `analysis_options.yaml`.
- [Mermaid — Sintaxe de Flowcharts](https://mermaid.js.org/syntax/flowchart.html) — como criar diagramas técnicos renderizados nativamente no GitHub.
