# Biblioteca

Aplicativo Android (Flutter) independente, inspirado na organização e na experiência de cadastro por câmera do Bookmory, com estatísticas de leitura por idioma e organização física da biblioteca.

> **Estado:** Etapa 3 — **prova de conceito do leitor ISBN** (compila; testes de unidade/integração passam; **ainda sem teste em aparelho físico**). As demais telas do Bookmory, estatísticas, idiomas e estantes virão depois da Consulta 4.

## Estrutura
```
packages/isbn_core     Dart puro: validação EAN-13/ISBN-10/13, consenso de leitura, dica de idioma   (21 testes)
packages/book_lookup   Provedores (Google Books, Open Library), correspondência de edição, fusão, erros tipados (19 testes)
lib/                   App Flutter: data (drift/SQLite), features/{scanner,add_book,library,diagnostics}
test/                  Fluxo de cadastro com SQLite real em memória (9 testes)
docs/reverse-engineering  Inventário, investigação e arquitetura do leitor
docs/testes            Protocolo de testes físicos + folha de códigos imprimível
tools/                 Gerador da folha de códigos de teste
ADVISOR-DECISIONS.md   Registro das consultas ao Advisor e das decisões
```

## Compilar
Flutter 3.38.5 (Dart 3.10.4) · Android SDK 36 · JDK 17+.
```bash
flutter pub get
dart run build_runner build --force-jit --delete-conflicting-outputs   # gera app_database.g.dart
flutter test && (cd packages/isbn_core && dart test) && (cd packages/book_lookup && dart test)
# release assinado: crie android/key.properties (fora do git) apontando para sua keystore
flutter build apk --release
```
Chave opcional do Google Books: `--dart-define=GOOGLE_BOOKS_API_KEY=…` (restrinja por pacote + SHA-1).

## Independência
Nome, pacote (`br.app.biblioteca`), código, banco e infraestrutura próprios. Nenhum código, imagem, fonte ou marca do Bookmory é reutilizado; só a **paleta do tema padrão** (cores) e padrões de organização foram observados.
