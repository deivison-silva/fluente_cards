# Guia Passo a Passo: Construindo o `fluent_cards` do Zero (Semana 1)

> **Registro histórico.** Este guia reproduz o projeto como ele era ao fim da Semana 1: repositório em memória, 11 testes, SM-2 sem passos intradia. Persistência com Drift, Home, Biblioteca, backup com histórico e os demais recursos vieram depois. O estado atual, os testes e a instalação no Android estão no [README principal](../README.md).

Esta documentação reproduz **do absoluto zero** todo o processo realizado na construção da **Semana 1** do projeto `fluent_cards`, com todos os comandos, estrutura de diretórios, códigos completos, decisões técnicas e validações finais.

---

## Pré-requisitos

- **Flutter SDK** (este projeto foi criado com **Flutter 3.47.9 / Dart 3.13.7**, canal `stable`).
- **Git** e uma conta no **GitHub** (para publicar o repositório e ativar o CI).
- Um emulador Android/iOS ou dispositivo físico conectado para executar `flutter run`.

Verifique seu ambiente antes de começar:

```bash
flutter --version
```

---

## Arquitetura Final da Semana 1

```mermaid
flowchart LR
  UI["ReviewPage (Flutter UI)"] --> Cubit["ReviewCubit (flutter_bloc)"]
  Cubit --> Scheduler["SpacedRepetitionScheduler (Pure Dart SM-2)"]
  Cubit --> RepoInterface["FlashcardRepository (Interface)"]
  RepoInterface -.-> InMem["InMemoryFlashcardRepository (Semana 1)"]
  RepoInterface -.-> Drift["DriftFlashcardRepository / SQLite (Semana 2)"]
```

---

## Ordem de Execução (Etapas)

Siga os guias na ordem exata abaixo:

| Etapa | Documento | O que você vai construir |
| :--- | :--- | :--- |
| **1** | [01-setup-e-estrutura.md](01-setup-e-estrutura.md) | Criar o projeto Flutter, instalar dependências (`flutter_bloc`, `equatable`, `bloc_test`) e montar a estrutura `feature-first`. |
| **2** | [02-camada-de-dominio.md](02-camada-de-dominio.md) | Criar a entidade `Flashcard`, o contrato `FlashcardRepository` e o algoritmo SM-2 em Dart puro (`SpacedRepetitionScheduler`). |
| **3** | [03-camada-de-dados.md](03-camada-de-dados.md) | Criar o `InMemoryFlashcardRepository` temporário com seed inicial de frases em inglês. |
| **4** | [04-estado-com-cubit.md](04-estado-com-cubit.md) | Modelar estados explícitos com `sealed class` (`ReviewState`) e implementar a lógica de sessão no `ReviewCubit`. |
| **5** | [05-interface-e-composicao.md](05-interface-e-composicao.md) | Construir a `ReviewPage` (Material 3 + `switch` exaustivo), configurar `FluentCardsApp` (`RepositoryProvider` + `BlocProvider`) e `main.dart`. |
| **6** | [06-testes-automatizados.md](06-testes-automatizados.md) | Escrever os 11 testes automatizados (unitários do SM-2, `bloc_test` do `ReviewCubit` e widget test da `ReviewPage`). |
| **7** | [07-ci-readme-e-validacao.md](07-ci-readme-e-validacao.md) | Configurar o GitHub Actions CI, criar o `README.md` técnico, rodar as validações locais e subir para o GitHub. |

---

## Mapa Completo de Arquivos Criados

Ao final da Etapa 7, você terá criado/editado exatamente estes **13 arquivos** (além da remoção de `test/widget_test.dart`):

```text
fluent_cards/
├── .github/
│   └── workflows/
│       └── ci.yml
├── lib/
│   ├── app/
│   │   └── app.dart
│   ├── features/
│   │   ├── cards/
│   │   │   ├── data/
│   │   │   │   └── in_memory_flashcard_repository.dart
│   │   │   └── domain/
│   │   │       ├── entities/
│   │   │       │   └── flashcard.dart
│   │   │       ├── repositories/
│   │   │       │   └── flashcard_repository.dart
│   │   │       └── spaced_repetition.dart
│   │   └── review/
│   │       └── presentation/
│   │           ├── cubit/
│   │           │   ├── review_cubit.dart
│   │           │   └── review_state.dart
│   │           └── pages/
│   │               └── review_page.dart
│   └── main.dart
├── test/
│   └── features/
│       ├── cards/
│       │   └── domain/
│       │       └── spaced_repetition_test.dart
│       └── review/
│           └── presentation/
│               ├── cubit/
│               │   └── review_cubit_test.dart
│               └── pages/
│                   └── review_page_test.dart
└── README.md
```

---

## Como usar este guia para realmente aprender (e não só copiar)

1. **Digite o código em vez de copiar/colar às cegas**, especialmente nas Etapas 2, 4 e 6 (SM-2, `ReviewCubit` e testes).
2. **Tente implementar cada classe lendo primeiro o contrato/responsabilidade** e use o código do guia como gabarito para comparar sua solução.
3. **Quebre propositalmente um teste ou remova um caso do `switch`** na `ReviewPage` para ver o compilador do Dart 3 e o `flutter test` te protegerem na prática.

---

## Conteúdos Complementares (Visão Geral)

Cada etapa possui links específicos no final do arquivo. Como referência central para toda a arquitetura do projeto:

- [Guia Oficial de Arquitetura do Flutter](https://docs.flutter.dev/app-architecture/guide) — separação em camadas (`UI`, `Data`, `Domain`) recomendada pelo time do Flutter.
- [Documentação Oficial da Biblioteca BLoC / Cubit](https://bloclibrary.dev/bloc-concepts/) — conceitos fundamentais de `Cubit`, fluxos de estado e boas práticas.
- [Dart 3 — Class Modifiers](https://dart.dev/language/class-modifiers) — explicação oficial de `sealed`, `final` e `abstract interface class`.
- [Visão Geral de Testes no Flutter](https://docs.flutter.dev/testing/overview) — diferença entre testes unitários, de widget e de integração.
