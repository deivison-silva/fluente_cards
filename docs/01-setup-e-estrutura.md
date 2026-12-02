# Etapa 1 — Setup do Projeto e Estrutura `feature-first`

Nesta etapa você cria o projeto Flutter do zero com organização limpa, adiciona apenas as dependências estritamente necessárias para a Semana 1 e prepara a árvore de pastas.

---

## 1. Criar o projeto Flutter

Execute no diretório onde você guarda seus projetos (ex: `/home/deivison/dev`):

```bash
flutter create \
  --org dev.deivisonsilva \
  --project-name fluent_cards \
  --platforms android,ios \
  fluent_cards
```

### Por que essas flags?
- `--org dev.deivisonsilva`: define o `applicationId` Android (`dev.deivisonsilva.fluent_cards`) e o Bundle Identifier iOS desde o início, evitando o genérico `com.example`.
- `--platforms android,ios`: gera apenas as plataformas mobile previstas no escopo da V1 (mantém o repositório enxuto).

Entre na pasta do projeto:

```bash
cd fluent_cards
```

---

## 2. Instalar as dependências

Adicione as dependências de produção (`flutter_bloc` e `equatable`) e a dependência de teste (`bloc_test`):

```bash
flutter pub add flutter_bloc equatable
flutter pub add --dev bloc_test
```

### Por que cada pacote?
- **`flutter_bloc` (`^9.1.1`)**: fornece `Cubit`, `BlocProvider`, `BlocBuilder` e `RepositoryProvider`.
- **`equatable` (`^3.0.0`)**: simplifica comparação por valor (`==` e `hashCode`) nas entidades (`Flashcard`) e estados (`ReviewState`), essencial para evitar rebuilds desnecessários e permitir asserções limpas nos testes.
- **`bloc_test` (`^10.0.0`)**: fornece `blocTest(...)` para validar a sequência exata de estados emitidos pelo `ReviewCubit`.

---

## 3. Remover o teste boilerplate padrão

O `flutter create` gera um `test/widget_test.dart` acoplado ao app contador padrão. Remova-o para não quebrar o `flutter test` quando substituirmos o `main.dart`:

```bash
rm -f test/widget_test.dart
```

---

## 4. Criar a estrutura de diretórios `feature-first`

Crie todas as pastas de `lib/`, `test/` e `.github/` de uma vez:

```bash
mkdir -p \
  lib/app \
  lib/features/cards/domain/entities \
  lib/features/cards/domain/repositories \
  lib/features/cards/data \
  lib/features/review/presentation/cubit \
  lib/features/review/presentation/pages \
  test/features/cards/domain \
  test/features/review/presentation/cubit \
  test/features/review/presentation/pages \
  .github/workflows
```

### Por que `feature-first` pragmática?
Em vez de separar o app inteiro por tipo de arquivo (`models/`, `controllers/`, `screens/`), agrupamos por **funcionalidade** (`cards` e `review`) e só criamos as camadas que realmente fazem sentido (`domain`, `data`, `presentation`). Não criamos pastas de *use cases* vazios onde uma interface de repositório + uma classe pura de domínio já resolvem com clareza.

---

## Checklist da Etapa 1

- [ ] Projeto criado com `flutter create`
- [ ] `flutter_bloc`, `equatable` e `bloc_test` adicionados ao `pubspec.yaml`
- [ ] `test/widget_test.dart` removido
- [ ] Estrutura de pastas criada

---

## Conteúdos Complementares

- [Flutter CLI Reference (`flutter create`, `pub add`)](https://docs.flutter.dev/reference/flutter-cli) — opções e flags oficiais da CLI do Flutter.
- [Flutter App Architecture Guide](https://docs.flutter.dev/app-architecture/guide) — como organizar camadas e responsabilidades sem *over-engineering*.
- [Pacote `flutter_bloc` no pub.dev](https://pub.dev/packages/flutter_bloc) — documentação de instalação e visão geral.
- [Pacote `equatable` no pub.dev](https://pub.dev/packages/equatable) — por que usar igualdade por valor em Dart.
- [Pacote `bloc_test` no pub.dev](https://pub.dev/packages/bloc_test) — utilitário oficial para testar `Cubit` e `Bloc`.

**Próxima etapa:** [02-camada-de-dominio.md](02-camada-de-dominio.md)
